"""Read only the six live test windows. Fail closed if the desktop changes."""
import atexit, json, os, select, subprocess, time
from pathlib import Path

root = Path(__file__).resolve().parents[1]
helper = root/'dist/Bowtie.app/Contents/Helpers/BowtieWindows'
frames = root/'.build/test-frames.json'
env = dict(os.environ, PANERU_MACH_SERVICE='app.bowtie.mac.windows.'+str(os.getuid()), RUST_LOG='error')

stream = subprocess.Popen([helper,'send-cmd','bowtie','stream'], env=env,
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE)

@atexit.register
def disconnect():
    stream.stdin.close()
    try: stream.wait(timeout=2)
    except subprocess.TimeoutExpired: stream.terminate()

def query(*args):
    stream.stdin.write((json.dumps(['bowtie', *args])+'\n').encode())
    stream.stdin.flush()
    if not select.select([stream.stdout], [], [], 6)[0]:
        raise TimeoutError('Bowtie timed out')
    response = json.loads(stream.stdout.readline())
    if 'error' in response: raise RuntimeError(response['error'])
    return response

def fixture():
    if Path(str(frames)+'.finish').exists():
        raise RuntimeError('Fixture stopped')
    return json.loads(frames.read_text())

def wait_for_frames():
    """Allow AppKit animations to finish, including on a busy CI machine."""
    start = stable_since = time.monotonic()
    previous = fixture()
    while time.monotonic() - start < 5:
        time.sleep(.05)
        current = fixture()
        now = time.monotonic()
        if current != previous:
            stable_since = now
            previous = current
        if now - start >= .76 and now - stable_since >= .25:
            return
    raise TimeoutError("Fixture window frames did not settle within five seconds")

def state(ids):
    doc = query('snapshot')
    display = next(d for d in doc['displays'] if d['active'])
    workspace = next(w for w in display['workspaces'] if w['active'])
    columns = [c for c in workspace['columns'] if any(t['id'] in ids for t in c['windows'])]
    floating = [t for t in workspace['floating'] if t['id'] in ids]
    tiles = [t for c in columns for t in c['windows']] + floating
    if (len(ids) != 6 or len(tiles) != 6 or {t['id'] for t in tiles} != set(ids) or
        any(t['bundle_id'] != 'app.bowtie.testwindows' for t in tiles)):
        raise RuntimeError('Expected six isolated Bowtie test windows on the current desktop')
    return display['frame']['width'], columns, [t['id'] for t in floating]
