"""Brings PolarisPath/Guides.lua up to date with the builds on Icy Veins (levelling, and raids and
dungeons at level 60) and Talents Forever (levelling, and raids).

    python3 tools/update_guides.py [--pages FOLDER] [--dry-run]

Only which talents a build takes, and in which order, is read. Every build is checked against the talent rules
before it's used; one that can't be read or doesn't fit keeps its old order and is reported. --pages reads saved
pages from a folder (named like icy-veins_shadow-priest.html) instead of the web.

When something changed, the addon's version goes up by one and CHANGELOG.md says which builds are new.
Exit code: 0 all fine, 1 something needs a look (what could be updated has been).

Wowhead isn't read: its terms don't allow automatic reading. Its builds change only by hand."""
import datetime, html, json, os, re, sys, time, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = ROOT + '/PolarisPath/'
ICY, FOREVER = 'Icy Veins', 'Talents Forever'
SPECS = {
    'WARRIOR': ('arms', 'fury', 'protection'), 'PALADIN': ('holy', 'protection', 'retribution'),
    'HUNTER': ('beast-mastery', 'marksmanship', 'survival'), 'ROGUE': ('assassination', 'combat', 'subtlety'),
    'PRIEST': ('discipline', 'holy', 'shadow'), 'SHAMAN': ('elemental', 'enhancement', 'restoration'),
    'MAGE': ('arcane', 'fire', 'frost'), 'WARLOCK': ('affliction', 'demonology', 'destruction'),
    'DRUID': ('balance', 'feral', 'restoration'),
}
# Icy Veins' raid and dungeon builds: each spec's role in its page's address, and the heading on that page of every build
# used here by the name it has in Guides.lua. Its PvP and solo farming builds are left out.
ROLES = {
    'DRUID': ('ranged-dps', 'melee-dps-and-tank', 'healer'),
    'HUNTER': ('ranged-dps', 'ranged-dps', 'melee-dps'),
    'MAGE': ('ranged-dps', 'ranged-dps', 'ranged-dps'),
    'PALADIN': ('healer', 'tank', 'melee-dps'),
    'PRIEST': ('healer', 'healer', 'ranged-dps'),
    'ROGUE': ('melee-dps', 'melee-dps', 'melee-dps'),
    'SHAMAN': ('ranged-dps', 'melee-dps', 'healer'),
    'WARLOCK': ('ranged-dps', 'ranged-dps', 'ranged-dps'),
    'WARRIOR': ('melee-dps', 'melee-dps', 'tank'),
}
LEVEL60 = {
    ('WARRIOR', 1): {
        "Arms, two-handed": "Mortal Strike Two Handed Build",
    },
    ('WARRIOR', 2): {
        "Fury, dual wield": "Bloodthirst Dual Wield Build",
    },
    ('WARRIOR', 3): {
        "Protection, raids": "Raid Build",
        "Protection, dungeons": "Dungeon Farming Build",
    },
    ('PALADIN', 1): {
        "Holy, Light's Vigil": "Light's Vigil Talent Build",
    },
    ('PALADIN', 2): {
        "Protection, toughest": "Deep Protection Talent Build",
        "Protection, more damage": "Deep Holy Talent Build",
    },
    ('PALADIN', 3): {
        "Retribution": "Unsealed Wrath Talent Build",
        "Retribution, Holy Shock": "Shockadin Talent Build",
    },
    ('HUNTER', 1): {
        "Beast Mastery": "PvE Talent Build",
    },
    ('HUNTER', 2): {
        "Marksmanship, no pet": "Lone Wolf PvE Talent Build",
        "Marksmanship, with a pet": "Pet PvE Talent Build",
    },
    ('HUNTER', 3): {
        "Survival, melee and ranged": "Melee Weaving Hunter Build",
        "Survival, melee only": "Melee Hunter Build",
        "Survival, ranged with melee": "Melee-Weaving Ranged Talent Build",
        "Survival, ranged only": "Ranged-Only Talent Build",
    },
    ('ROGUE', 1): {
        "Assassination, Mutilate": "Mutilate Assassination",
    },
    ('ROGUE', 2): {
        "Combat, Sinister Strike": "Sinister Strike Combat",
        "Combat, Backstab": "Backtstab Combat",
        "Combat, Venom": "Venom Combat",
    },
    ('ROGUE', 3): {
        "Subtlety, bleeds": "Subtlety Bleed Build",
    },
    ('PRIEST', 1): {
        "Discipline": "The Mitigation Machine",
    },
    ('PRIEST', 2): {
        "Holy": "Full Throttle Group Healer",
    },
    ('PRIEST', 3): {
        "Shadow": "Cookie Cutter Talent Build",
    },
    ('SHAMAN', 1): {
        "Elemental, group support": "Elemental PvE Raid Support Talent Build",
        "Elemental, most damage": "Elemental PvE Raid Maximum Throughput Talent Build",
    },
    ('SHAMAN', 2): {
        "Enhancement, raids": "Standard Endgame PvE Build",
        "Enhancement, dungeons": "Solo and Dungeon Level 60 Build",
    },
    ('SHAMAN', 3): {
        "Restoration": "Restoration Standard Talent Build",
    },
    ('MAGE', 1): {
        "Arcane": "Arcane Fire Talent Build",
    },
    ('MAGE', 2): {
        "Fire, Frostfire Bolt": "Frostfire Bolt Talent Build",
        "Fire, Arcane Blast": "Fire Arcane Talent Build",
    },
    ('MAGE', 3): {
        "Frost, dungeons": "Deep Frost Build",
        "Frost, raids, more mana": "Cone of Cold Raiding Build - Arcane Meditation",
        "Frost, raids, more damage": "Cone of Cold Raiding Build - Incineration",
    },
    ('WARLOCK', 1): {
        "Affliction, Wrack": "Wrack Build",
    },
    ('WARLOCK', 2): {
        "Demonology, Succubus": "Demonic Pact Succubus Build",
    },
    ('WARLOCK', 3): {
        "Destruction, fire": "Demonic Sacrifice Destruction Fire Talent Build",
        "Destruction, damage over time": "Pandemic Destruction DoT Talent Build",
    },
    ('DRUID', 1): {
        "Balance": "Balance Default - Eclipse & DoTs",
    },
    ('DRUID', 2): {
        "Feral, bear": "Bear Tank Focused Talent Build",
        "Feral, cat": "Cat DPS Talent Build",
        "Feral, bear and cat": "Hybrid Bear and Cat Talent Build",
    },
    ('DRUID', 3): {
        "Restoration": "Restoration Default Build",
    },
}
ONE = "abcdefghjkmnpqrstvwzxyilou468-~!"  # the same letters as Link.lua
ALL = "ABCDEFGHJKMNPQRSTVWZXYILOU579_^."
MAX_POINTS = 51


class Unreadable(Exception):
    pass


def read(path):
    with open(path, encoding='utf-8', newline='') as f:
        return f.read()


def write(path, text):
    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(text)


def load_trees():
    """{class: [tree, ...]}, a tree being a list of (node, row, ranks, needed node, needed ranks)"""
    trees, cls = {}, None
    for line in read(ADDON + 'Data.lua').splitlines():
        if m := re.match(r'    ([A-Z]+) = \{', line):
            cls = trees[m[1]] = []
        elif re.match(r'        \{ name', line):
            cls.append([])
        elif m := re.match(r'            \{ (\d+), (\d), \d, (\d), \d+, "[^"]*", "[^"]*"(?:, (\d+), (\d))? \}', line):
            cls[-1].append(tuple(int(x or 0) for x in m.groups()))
    assert len(trees) == 9 and all(len(t) == 3 for t in trees.values())
    return trees


def check(trees, picks):
    """Plays the points one by one. Raises Unreadable at the first the game wouldn't allow."""
    info = {n[0]: (t, n) for t, tree in enumerate(trees) for n in tree}
    ranks, spent = {}, [0, 0, 0]
    if not 1 <= len(picks) <= MAX_POINTS:
        raise Unreadable('%d points' % len(picks))
    for i, node in enumerate(picks, 1):
        t, (_, row, most, needs, needed) = info[node]
        if ranks.get(node, 0) >= most or spent[t] < 5 * row or ranks.get(needs, 0) < needed:
            raise Unreadable('point %d is not allowed' % i)
        ranks[node] = ranks.get(node, 0) + 1
        spent[t] += 1


def arrange(trees, picks):
    """The same points in an order the game allows, as close to the given one as can be. At level 60 a calculator's
    order may have been changed since and no longer work, but all points are spent at once then."""
    left, done = list(picks), []
    while left:
        for i, node in enumerate(left):
            try:
                check(trees, done + [node])
            except Unreadable:
                continue
            done.append(left.pop(i))
            break
        else:
            raise Unreadable('%d points that are not allowed' % len(left))
    check(trees, done)
    return done


def encode(trees, picks):
    where = {n[0]: (t, i, n[2]) for t, tree in enumerate(trees) for i, n in enumerate(tree)}
    out, last = '', None
    for node in picks:
        t, i, most = where[node]
        if t != last:
            out, last = out + str(t), t
        out += ONE[i]
        if most > 1 and out.endswith(ONE[i] * most):
            out = out[:-most] + ALL[i]
    return out


def from_icy(trees, letters, text):
    nodes = [n[0] for tree in trees for n in tree]
    if any(ch not in letters for ch in text):
        raise Unreadable('a talent this version does not know')
    return [nodes[letters.index(ch)] for ch in text]


LAYOUT = '12'  # Talents Forever's talent layout that Data.lua matches
FOREVER_LETTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz056789'


def from_forever(trees, text):
    """digits-digits-digits-order-layout. In the order a letter fills a talent; 1 to 4 after it is how many points
    it gets for now."""
    parts = text.split('-')
    if len(parts) == 4:  # no order given
        parts.insert(3, '')
    if len(parts) != 5 or not all(re.fullmatch(r'\d*', p) for p in parts[:3]):
        raise Unreadable('a link of another shape')
    if parts[4] != LAYOUT:
        raise Unreadable('talent layout %s instead of %s' % (parts[4], LAYOUT))
    nodes, left = [], {}
    for tree, digits in zip(trees, parts[:3]):
        if len(digits) > len(tree):
            raise Unreadable('more talents than this version knows')
        for i, n in enumerate(tree):
            nodes.append(n[0])
            left[n[0]] = int(digits[i]) if i < len(digits) else 0
    if not parts[3]:  # only the talents, without an order: the main tree first, from the top
        return [n for i in sorted(range(3), key=lambda i: -sum(map(int, parts[i])))
                for t in trees[i] for n in [t[0]] * left[t[0]]]
    picks = []
    steps = re.findall(r'([A-Za-z05-9])([1-4]?)', parts[3])
    if ''.join(a + b for a, b in steps) != parts[3]:
        raise Unreadable('a link of another shape')
    for letter, count in steps:
        i = FOREVER_LETTERS.index(letter)
        if i >= len(nodes):
            raise Unreadable('more talents than this version knows')
        n = int(count) if count else left[nodes[i]]
        if not 0 < n <= left[nodes[i]]:
            raise Unreadable("the order doesn't match the talents")
        left[nodes[i]] -= n
        picks += [nodes[i]] * n
    if any(left.values()):
        raise Unreadable("the order doesn't match the talents")
    return picks


class Pages:
    def __init__(self, folder):
        self.folder, self.seen, self.last, self.refused = folder, {}, 0, {}

    def get(self, name, url):
        site = url.split('/')[2]
        if site in self.refused:  # it said no, so it isn't asked again today
            raise self.refused[site]
        if url not in self.seen:
            try:
                self.seen[url] = self.load(name, url)
            except OSError as e:
                self.seen[url] = Unreadable(getattr(e, 'code', None) and 'the site answered %s' % e.code or str(e))
                if getattr(e, 'code', None) in (403, 429):
                    self.refused[site] = self.seen[url]
        if isinstance(self.seen[url], Exception):
            raise self.seen[url]
        return self.seen[url]

    def load(self, name, url):
        if self.folder:
            return read(self.folder + '/' + name + '.html')
        time.sleep(max(0, self.last + 2 - time.time()))  # no faster than a person clicking through
        request = urllib.request.Request(url, headers={'User-Agent': 'PolarisPath-guide-check/1.0'})
        try:
            with urllib.request.urlopen(request, timeout=30) as r:
                return r.read().decode('utf-8', 'replace')
        finally:
            self.last = time.time()


def icy_builds(pages, cls, spec):
    name = spec + '-' + cls.lower()
    page = pages.get('icy-veins_' + name, 'https://www.icy-veins.com/wow-forever/%s-leveling' % name)
    return re.findall(r'data-talentcalculator-pointsurl="#tc-([0-9A-Za-z]+)[~"]', page)


def icy_build60(pages, cls, tab, name):
    """The raid or dungeon build under the heading that LEVEL60 has for it"""
    page_name = '%s-%s-%s-pve-spec-builds-talents' % (SPECS[cls][tab - 1], cls.lower(), ROLES[cls][tab - 1])
    page = pages.get('icy-veins_' + page_name, 'https://www.icy-veins.com/wow-forever/' + page_name)
    wanted, heading, found = LEVEL60[cls, tab][name], None, []
    for head, build in re.findall(r'<h[2-4]\b[^>]*>(.*?)</h[2-4]>|data-talentcalculator-pointsurl="#tc-([0-9A-Za-z]+)[~"]',
                                  page, re.S):
        if build and heading == wanted:
            found.append(build)
        elif not build:
            heading = ' '.join(html.unescape(re.sub(r'<[^>]*>', '', head)).split())
    if len(found) != 1:
        raise Unreadable('%d builds called "%s" on the page instead of 1' % (len(found), wanted))
    return found[0]


def forever_build(pages, cls, spec, guide):
    """(level it runs to, link) from a spec's own guide, or from the order most players plan"""
    c = cls.lower()
    path = c + '/leveling' + ('/' + spec if guide else '')
    page = pages.get('talents-forever_' + path.replace('/', '_'), 'https://talentsforever.com/' + path)
    links = re.findall(r'<a\b[^>]*\bhref="(?:https://talentsforever\.com)?/%s/(\d\d)/([0-9A-Za-z-]+)"[^>]*>(.*?)</a>' % c, page, re.S)
    if guide:
        links = [l for l in links if l[0] == '60']
    else:
        label = spec.replace('-', ' ')
        links = [l for l in links if re.search(r'Open this %s[\w ]* order in the calculator' % label, l[2], re.I)]
    if len({l[:2] for l in links}) != 1:
        raise Unreadable('%d builds where there was one' % len({l[:2] for l in links}))
    return int(links[0][0]), links[0][1]


def forever_raid(pages, cls, name):
    """The link of the build its raid course tells a spec to load. In Guides.lua that's "Arms, raids"."""
    c = cls.lower()
    page = pages.get('talents-forever_%s_raid' % c, 'https://talentsforever.com/%s/raid/course/data.json' % c)
    try:
        link = json.loads(page)['visuals']['raid-builds']['by'][name.split(',')[0]]['href']
    except (ValueError, KeyError, TypeError):
        raise Unreadable('no raid build on the page')
    m = re.fullmatch(r'/%s/60/([0-9A-Za-z-]+)' % c, link)
    if not m:
        raise Unreadable('a link of another shape')
    return m[1]


ROW = re.compile(r'(            \{ )(\d), "([^"]*)", "([^"]*)"((?:, \d+, \d+)?)( \},)')


def update(pages):
    trees, text = load_trees(), read(ADDON + 'Guides.lua')
    body, tail = text.split('ns.IcyLetters = {')
    letters = dict(re.findall(r'    ([A-Z]+) = "([^"]+)"', tail))
    lines, cls, source, sixty, rows = body.split('\n'), None, None, False, []
    for i, line in enumerate(lines):
        if m := re.match(r'    ([A-Z]+) = \{', line):
            cls = m[1]
        elif m := re.match(r'        \{ from = "([^"]+)"', line):
            source, sixty = m[1], 'level60 = true' in line
        elif m := ROW.fullmatch(line.rstrip('\r')):
            rows.append((i, cls, source, int(m[2]), m, sixty))
    changed, problems = [], []
    for i, cls, source, tab, m, sixty in rows:
        spec, name, levels = SPECS[cls][tab - 1], m[3], m[5]
        site = source + (', level 60' if sixty else '')
        try:
            if sixty and source == FOREVER:
                picks = arrange(trees[cls], from_forever(trees[cls], forever_raid(pages, cls, name)))
            elif sixty:
                picks = arrange(trees[cls], from_icy(trees[cls], letters[cls], icy_build60(pages, cls, tab, name)))
            elif source == ICY:
                same = [r[0] for r in rows if r[1:4] == (cls, source, tab) and not r[5]]
                builds = icy_builds(pages, cls, spec)
                if len(builds) != len(same):
                    raise Unreadable('%d builds on the page instead of %d' % (len(builds), len(same)))
                picks = from_icy(trees[cls], letters[cls], builds[same.index(i)])
            elif source == FOREVER:
                last, link = forever_build(pages, cls, spec, name.endswith('guide'))
                picks = from_forever(trees[cls], link)
                levels = '' if last == 60 else ', 10, %d' % last
            else:
                continue
            check(trees[cls], picks)
        except Unreadable as e:
            problems.append('%s %s (%s): %s' % (cls.title(), name, site, e))
            continue
        order = encode(trees[cls], picks)
        if (order, levels) != (m[4], m[5]):
            lines[i] = '%s%d, "%s", "%s"%s%s' % (m[1], tab, name, order, levels, m[6])
            changed.append('%s: %s (%s)' % (cls.title(), name, site))
    return '\n'.join(lines) + 'ns.IcyLetters = {' + tail, changed, problems


def release(text, changed):
    today = datetime.date.today()
    write(ADDON + 'Guides.lua', re.sub(r'(ns\.GUIDES_DATE = ")[^"]*', r'\g<1>' + today.isoformat(), text))
    toc = read(ADDON + 'PolarisPath.toc')
    a, b, c = re.search(r'## Version: (\d+)\.(\d+)\.(\d+)', toc).groups()
    version = '%s.%s.%d' % (a, b, int(c) + 1)
    write(ADDON + 'PolarisPath.toc', re.sub(r'## Version: [\d.]+', '## Version: ' + version, toc))
    log = ROOT + '/CHANGELOG.md'
    old = read(log) if os.path.exists(log) else '# Changelog\n'
    head, _, rest = old.partition('\n')
    write(log, '%s\n\n## %s\n\nThe guides changed, so these builds did too:\n\n%s\n%s'
          % (head, version, '\n'.join('- ' + c for c in changed), rest))
    return version


def main(args):
    folder = args[args.index('--pages') + 1] if '--pages' in args else None
    text, changed, problems = update(Pages(folder))
    for c in changed:
        print('changed:', c)
    for p in problems:
        print('needs a look:', p)
    if changed and '--dry-run' not in args:
        print('version', release(text, changed))
    elif not changed:
        print('nothing changed')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
