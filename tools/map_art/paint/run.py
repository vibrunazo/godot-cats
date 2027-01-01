"""python run.py <name> <aspect> [reference image] ...   prompt in <name>.txt in the current folder, picture and log beside it. <name>_a and <name>_b can share <name>.txt."""
import shutil,subprocess,sys,time,re,json
from pathlib import Path
here=Path.cwd(); name,aspect,refs=sys.argv[1],sys.argv[2],sys.argv[3:]
text=here/(name+'.txt')
if not text.exists(): text=here/(name.rpartition('_')[0]+'.txt')
lst="\n".join(f"{i}. {here/r}" for i,r in enumerate(refs,1))
given=f"and these reference images in this order:\n{lst}" if refs else "and no reference images."
ask=f"""Have the image generator subagent make exactly one picture. Give it the prompt between the markers word for word, the image name "{name}", aspect ratio {aspect}, the highest resolution it offers, {given}
Don't run shell commands, don't edit files, and don't make a second picture. Only if the server answers 503 'no capacity', try the same call again, up to 4 times. Then answer with the absolute path of the picture. If it fails, answer with the exact error.
<<<PROMPT
{text.read_text(encoding='utf-8')}
PROMPT>>>"""
t=time.time()
r=subprocess.run([shutil.which('agy'),'--model','gemini-4-hydrogen-low','--output-format','json','-p',ask],cwd=here,capture_output=True,text=True,encoding='utf-8',timeout=280,stdin=subprocess.DEVNULL)
(here/(name+'.log')).write_text(r.stdout+'\n--stderr--\n'+r.stderr,encoding='utf-8')
m=re.search(r'"conversation_id":"([^"]+)"',r.stdout); got=[]
if m: got=sorted((Path.home()/'.gemini/antigravity-cli/brain'/m[1]).rglob(name+'*.*'),key=lambda p:p.stat().st_mtime)
got=[p for p in got if p.suffix.lower() in('.jpg','.jpeg','.png','.webp')]
if got: shutil.copy2(got[-1],here/(name+got[-1].suffix)); print(name,round(time.time()-t),'s ok',got[-1].suffix)
else: print(name,round(time.time()-t),'s NO PICTURE',r.returncode,r.stdout[-600:],r.stderr[-300:])
