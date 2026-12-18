"""End-to-end desktop smoke test: two unmodified release executables via X11.
Run with: source tools/environment.sh; python3 tools/test_linux_export.py path/to/extracted/IndustrialRogue.x86_64
"""
import sys
import tempfile
import os,subprocess as sp,ctypes as C,time,pathlib
x=C.CDLL("libX11.so.6")
t=C.CDLL("libXtst.so.6")
x.XOpenDisplay.restype=C.c_void_p
procs=[]
root=pathlib.Path(tempfile.mkdtemp(dir=".local-test",prefix="release.")).resolve()
print(root,flush=True)
bin=pathlib.Path(sys.argv[1]).resolve(strict=True)
def start(i):
 r,w=os.pipe()
 procs.append(sp.Popen([os.environ.get('XVFB','Xvfb'),'-displayfd',str(w),'-screen','0','800x450x24','-nolisten','tcp'],pass_fds=(w,)))
 os.close(w)
 display=':'+os.read(r,80).decode().strip()
 env=os.environ.copy()
 env['DISPLAY']=display
 env['LIBGL_ALWAYS_SOFTWARE']='1'
 env['LP_NUM_THREADS']='1'
 for key in ['DATA','CONFIG','CACHE']: env['XDG_'+key+'_HOME']=str(root/i/key)
 user=root/i/'DATA/godot/app_userdata/Night - Концерн Зенит'
 user.mkdir(parents=True,exist_ok=True)
 (user/'settings.cfg').write_text('[game]\nquality=0\n')
 (user/'network.cfg').write_text('[net]\nnick="'+i+'"\n')
 procs.append(sp.Popen(['stdbuf','-oL',bin,'--resolution','800x450','--audio-driver','Dummy','--max-fps','60','--windowed','--disable-render-loop','--time-scale','3'],cwd=bin.parent,env=env,stdout=(root/(i+'.log')).open('w'),stderr=sp.STDOUT))
 return env,C.c_void_p(x.XOpenDisplay(display.encode()))
def click(a,px,py):
 env,d=a
 t.XTestFakeMotionEvent(d,-1,int(px*.625),int(py*.625),0)
 x.XFlush(d)
 time.sleep(.14)
 for v in [1,0]:
  t.XTestFakeButtonEvent(d,1,v,0)
  x.XFlush(d)
  time.sleep(.15)

def drive(instance, key, down):
 d=instance[1]
 t.XTestFakeKeyEvent(d,x.XKeysymToKeycode(d,ord(key)),int(down),0)
 x.XFlush(d)

def wait_both(label,timeout):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  logs=[(root/(name+'.log')).read_text() for name in ['Host','Client']]
  if any("ERROR" in log for log in logs): raise RuntimeError(logs)
  if all(label in log for log in logs):
   print(label,flush=True)
   return logs
  time.sleep(.25)
 raise TimeoutError((label,logs))

try:
 host=start('Host')
 client=start('Client')
 time.sleep(4)
 for instance in [host,client]:
  click(instance,130,100)
  click(instance,250,333)
 click(host,260,271)
 click(client,260,334)
 click(host,246,491)
 time.sleep(2)
 click(client,246,492)
 time.sleep(4)
 for instance in [host,client]: click(instance,315,585)
 time.sleep(1)
 click(host,624,585)
 wait_both('COOP combat',20)
 # Only the client changes view. Both drivers reverse, turn and apply the handbrake.
 drive(client,'v',True)
 time.sleep(.1)
 drive(client,'v',False)
 for instance in [host,client]:
  drive(instance,'s',True)
  drive(instance,'d',True)
 time.sleep(.45)
 for instance in [host,client]:
  drive(instance,'s',False)
  drive(instance,' ',True)
 time.sleep(.24)
 for instance in [host,client]:
  drive(instance,' ',False)
  drive(instance,'d',False)
 for name in ['Host','Client']:
  path=root/name/'DATA/godot/app_userdata/Night - Концерн Зенит/driving.cfg'
  if name=='Host': assert not path.exists()
  else: assert 'outside=false' in path.read_text()
 print('Independent V and original user directory verified',flush=True)
 for instance in [host,client]:
  drive(instance,'w',True)
  drive(instance,'a',True)
 logs=wait_both('COOP results',225)
 for instance in [host,client]:
  drive(instance,'a',False)
  drive(instance,'w',False)
 results=[next(line for line in log.splitlines() if 'COOP results' in line) for log in logs]
 assert results[0]==results[1],results
 print(results[0],flush=True)
 time.sleep(1)
 click(host,460,585)
 wait_both('COOP workshop',15)
 click(host,953,581)
 time.sleep(3)
 logs=wait_both('SESSION exit',5)
 assert 'Хост завершил сессию' in logs[1]
 for name in ['Host','Client']:
  assert next((root/name/'DATA').rglob("profile.save")).stat().st_size>0
 print("EXPORT PASS")
finally:
 for p in reversed(procs):
  p.terminate()
  p.wait(timeout=10)
