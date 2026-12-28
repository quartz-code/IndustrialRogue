"""End-to-end desktop smoke test: two unmodified release executables via X11.
Run with: source tools/environment.sh; python3 tools/test_linux_export.py path/to/extracted/IndustrialRogue.x86_64
"""
import sys
import tempfile
import select
import os,subprocess as sp,ctypes as C,time,pathlib
x=C.CDLL("libX11.so.6")
t=C.CDLL("libXtst.so.6")
Display=C.c_void_p
Window=C.c_ulong
x.XOpenDisplay.argtypes=[C.c_char_p]
x.XOpenDisplay.restype=Display
x.XDefaultRootWindow.argtypes=[Display]
x.XDefaultRootWindow.restype=Window
x.XQueryTree.argtypes=[Display,Window,C.POINTER(Window),C.POINTER(Window),C.POINTER(C.POINTER(Window)),C.POINTER(C.c_uint)]
x.XFetchName.argtypes=[Display,Window,C.POINTER(C.c_void_p)]
x.XFree.argtypes=[C.c_void_p]
x.XSetInputFocus.argtypes=[Display,Window,C.c_int,C.c_ulong]
x.XGetInputFocus.argtypes=[Display,C.POINTER(Window),C.POINTER(C.c_int)]
x.XSync.argtypes=[Display,C.c_int]
x.XFlush.argtypes=[Display]
x.XKeysymToKeycode.argtypes=[Display,C.c_ulong]
x.XKeysymToKeycode.restype=C.c_ubyte
t.XTestFakeMotionEvent.argtypes=[Display,C.c_int,C.c_int,C.c_int,C.c_ulong]
t.XTestFakeButtonEvent.argtypes=[Display,C.c_uint,C.c_int,C.c_ulong]
t.XTestFakeKeyEvent.argtypes=[Display,C.c_uint,C.c_int,C.c_ulong]
procs=[]
root=pathlib.Path(tempfile.mkdtemp(dir=".local-test",prefix="release.")).resolve()
print(root,flush=True)
bin=pathlib.Path(sys.argv[1]).resolve(strict=True)

def focus_game(d, proc, name):
 # Xvfb has no window manager to assign keyboard focus. Wait for the Godot
 # window to be mapped and named before sending the menu's keyboard/mouse events.
 assert d, (name, "cannot open X display")
 deadline=time.monotonic()+25
 while time.monotonic()<deadline and proc.poll() is None:
  root_id,parent=Window(),Window()
  count=C.c_uint()
  children=C.POINTER(Window)()
  target=0
  if x.XQueryTree(d,x.XDefaultRootWindow(d),C.byref(root_id),C.byref(parent),C.byref(children),C.byref(count)):
   for i in range(count.value):
    title=C.c_void_p()
    if x.XFetchName(d,children[i],C.byref(title)) and title.value:
     try:
      if C.string_at(title).startswith(b"IndustrialRogue"):
       target=children[i]
       break
     finally:
      x.XFree(title)
   if children: x.XFree(children)
  if target:
   x.XSetInputFocus(d,target,1,0)
   x.XSync(d,0)
   active=Window()
   state=C.c_int()
   x.XGetInputFocus(d,C.byref(active),C.byref(state))
   if active.value==target:
    print(name,"window focused",flush=True)
    time.sleep(.45)
    return
  time.sleep(.25)
 raise TimeoutError((name,"IndustrialRogue window not ready",(root/(name+'.log')).read_text()))

def start(i):
 r,w=os.pipe()
 procs.append(sp.Popen([os.environ.get('XVFB','Xvfb'),'-displayfd',str(w),'-screen','0','800x450x24','-nolisten','tcp'],pass_fds=(w,)))
 os.close(w)
 try:
  if not select.select([r],[],[],15)[0]: raise TimeoutError((i,"Xvfb did not announce a display"))
  number=os.read(r,80).decode().strip()
  if not number.isdigit(): raise RuntimeError((i,"invalid Xvfb display",number))
 finally: os.close(r)
 display=':'+number
 env=os.environ.copy()
 env['DISPLAY']=display
 env['LIBGL_ALWAYS_SOFTWARE']='1'
 env['LP_NUM_THREADS']='1'
 for key in ['DATA','CONFIG','CACHE']: env['XDG_'+key+'_HOME']=str(root/i/key)
 user=root/i/'DATA/godot/app_userdata/Night - Концерн Зенит'
 user.mkdir(parents=True,exist_ok=True)
 (user/'settings.cfg').write_text('[game]\nquality=0\n')
 (user/'network.cfg').write_text('[net]\nnick="'+i+'"\n')
 game=sp.Popen(['stdbuf','-oL',bin,'--resolution','800x450','--audio-driver','Dummy','--max-fps','60','--windowed','--disable-render-loop','--time-scale','3'],cwd=bin.parent,env=env,stdout=(root/(i+'.log')).open('w'),stderr=sp.STDOUT)
 procs.append(game)
 d=Display(x.XOpenDisplay(display.encode()))
 focus_game(d,game,i)
 return env,d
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
 time.sleep(2)
 for instance in [host,client]:
  click(instance,130,100)
  click(instance,250,333)
 click(host,260,271)
 click(client,260,334)
 click(host,246,491)
 time.sleep(2)
 click(client,246,492)
 time.sleep(2)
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
 for _,display in [host,client]:
  t.XTestFakeButtonEvent(display,1,1,0)
  x.XFlush(display)
 time.sleep(5)
 for _,display in [host,client]:
  t.XTestFakeButtonEvent(display,1,0,0)
  x.XFlush(display)
 time.sleep(1)
 # Exercise host extraction through the actual pause menu.
 d=host[1]
 for down in (1,0):
  t.XTestFakeKeyEvent(d,x.XKeysymToKeycode(d,0xff1b),down,0)
  x.XFlush(d)
  time.sleep(.25)
 click(host,640,464)
 logs=wait_both('COOP results',30)
 assert all("COOP results true" in log for log in logs)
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
