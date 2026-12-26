"""Exercise the installed app's URL/shortcut command path on an isolated six-window Space."""
import subprocess
from live import wait_for_frames, fixture, query, root

ids = [row[1] for row in fixture()]
def desktop():
    doc = query("snapshot")
    display = next(d for d in doc["displays"] if d["active"])
    desk = next(w for w in display["workspaces"] if w["active"])
    windows = [w for c in desk["columns"] for w in c["windows"]] + desk["floating"]
    if (len(windows) != 6 or len(ids) != 6 or {w["id"] for w in windows} != set(ids)
        or any(w["bundle_id"] != "app.bowtie.testwindows" for w in windows)
        or doc["focused"] not in ids):
        raise RuntimeError("The six test windows must own the active desktop and focus")
    return desk["columns"], doc["focused"], display["frame"]["width"]

def command(cmd):
    desktop()
    subprocess.run([root / "Scripts/bowtiectl", *cmd.split()], check=True)
    wait_for_frames()
    cols, focus, width = desktop()
    frames = {row[1]: row[3:] for row in fixture()}
    groups = [[w['id'] for w in c['windows']] for c in cols]
    visible = [n for g in groups for n in g if 0 <= frames[n][0] <= width-frames[n][2]]
    print(cmd, groups, 'focus', focus, 'visible', visible, flush=True)
    return groups, focus, frames, visible

def run():
    problems = []
    def check(name, passed):
        print(name, "PASS" if passed else "FAIL", flush=True)
        if not passed: problems.append(name)
    cols, focus, width = desktop()
    def matches(frame, ratio):
        return abs(frame[2] + 10 - (width - 20) * ratio) < 2
    if len(cols) != 6:
        command("layout strip")
    order = [t['id'] for c in desktop()[0] for t in c['windows']]
    check("jump to first", command("jump 1")[1] == order[0])
    check("next column", command("focus east")[1] == order[1])
    check("previous column", command("focus west")[1] == order[0])
    check("last column", command("focus last")[1] == order[-1])
    check("jump to middle", command("jump 3")[1] == order[2])
    for name, shape in [('2',[1,1]),('3',[1,1,1]),('2+1',[2,1]),('1+2',[1,2]),('4',[2,2]),
                        ('5',[2,1,2]),('6',[2,2,2]),('strip',[1]*6)]:
        groups, selected, frames, visible = command('layout '+name)
        start = max(0,min(2-(sum(shape)-1)//2,6-sum(shape)))
        members = order[start:start+sum(shape)]
        group = [g for g in groups if g[0] in members]
        check('order '+name, [len(g) for g in group]==shape and [n for g in groups for n in g]==order)
        check('focus '+name, selected==order[2] and selected in visible)
        if name != 'strip':
            check('visible '+name, members == visible)
            for number in members:
                x,y,w,h=frames[number]
                if x<0 or x+w>width: print('  offscreen', number, frames[number])
    check('undo grid', [len(g) for g in command('undo')[0]] == [2,2,2])
    check('redo strip', len(command('redo')[0]) == 6)
    check('quarter', matches(command('width 0.25')[2][order[2]], .25))
    for action in ['balance', 'undo', 'redo']:
        _, focus, frames, visible = command(action)
        check(action + ' focus visible', focus == order[2] and focus in visible)
        print('widths', [frames[n][2] for n in order], flush=True)
        check(action + ' widths', all(matches(frames[n], .5 if action == 'undo' and n != order[2] else .25) for n in order))
    command('layout strip')
    if problems: raise AssertionError(problems)

if __name__ == '__main__':
    run()
