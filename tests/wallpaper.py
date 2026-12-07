"""Run with python tests/wallpaper.py; desktop commands are mocked."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class WallpaperTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.config = self.home / '.config/hypr'
        scripts = self.config / 'scripts'
        scripts.mkdir(parents=True)
        for name in ('Wallpaper.sh', 'WallustSwww.sh'):
            shutil.copy2(ROOT / 'scripts' / name, scripts / name)
        (self.config / 'UserScripts').mkdir()
        shutil.copy2(ROOT / 'UserScripts/WallpaperRandom.sh', self.config / 'UserScripts/WallpaperRandom.sh')
        self.effects = self.config / 'wallpaper_effects'
        self.effects.mkdir()
        (self.effects / '.wallpaper_current').write_text('original image')
        (scripts / 'Refresh.sh').write_text('#!/bin/bash\nexit 0\n')
        (scripts / 'Refresh.sh').chmod(0o755)
        self.bin = self.home / 'bin'
        self.bin.mkdir()
        stub = self.bin / 'stub'
        stub.write_text('''#!/usr/bin/python3
import json, os, pathlib, sys
name = pathlib.Path(sys.argv[0]).name
with open(os.environ['CALL_LOG'], 'a') as out:
    out.write(json.dumps([name, *sys.argv[1:]]) + '\\n')
args = sys.argv[1:]
if name == 'hyprctl':
    if args == ['-j', 'monitors']:
        print('[{"name":"DP-1","focused":true},{"name":"DP-2","focused":false}]')
    elif args[:2] == ['hyprpaper', 'listactive']:
        sys.exit(int(os.getenv('FAIL_READY', '0')))
    elif args[:2] == ['hyprpaper', 'wallpaper']:
        sys.exit(int(os.getenv('FAIL_SET', '0')))
elif name == 'pgrep':
    sys.exit(int(os.getenv('NO_DAEMON', '0')))
elif name == 'wallust':
    sys.exit(int(os.getenv('FAIL_WALLUST', '0')))
''')
        stub.chmod(0o755)
        for name in ('hyprctl', 'hyprpaper', 'pgrep', 'pkill', 'wallust', 'sleep'):
            (self.bin / name).symlink_to(stub)
        self.log = self.home / 'calls.jsonl'
        self.env = dict(os.environ, HOME=str(self.home), PATH=f'{self.bin}:/usr/bin:/bin',
                        XDG_RUNTIME_DIR=str(self.home), CALL_LOG=str(self.log))
        self.image = self.home / 'wall papers/quoted "name" $literal.png'
        self.image.parent.mkdir()
        self.image.write_text('new image')

    def run_script(self, *args, name='scripts/Wallpaper.sh', **env):
        return subprocess.run(['bash', str(self.config / name), *map(str, args)],
                              env=dict(self.env, **env), capture_output=True, text=True, timeout=10)

    def calls(self):
        return [json.loads(line) for line in self.log.read_text().splitlines()]

    def test_apply_persists_focused_monitor_and_updates_colors(self):
        result = self.run_script(self.image)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(['hyprctl', 'hyprpaper', 'wallpaper', f'DP-1,{self.image},cover'], self.calls())
        self.assertIn(f'    path = {self.effects}/hyprpaper/DP-1.wallpaper', (self.effects / 'hyprpaper/DP-1.conf').read_text())
        self.assertEqual((self.effects / 'hyprpaper/DP-1.wallpaper').read_text(), 'new image')
        self.assertEqual((self.effects / '.wallpaper_current').read_text(), 'new image')
        self.assertEqual((self.home / '.config/rofi/.current_wallpaper').resolve(), self.image)
        self.assertIn(['wallust', 'run', str(self.image), '-s'], self.calls())
        self.assertIn(['hyprctl', 'reload', 'config-only'], self.calls())

    def test_effect_preserves_original(self):
        result = self.run_script('--effect', self.image, 'DP-2')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.effects / '.wallpaper_current').read_text(), 'original image')
        self.assertTrue((self.effects / 'hyprpaper/DP-2.conf').is_file())
        self.assertIn('monitor = DP-2', (self.effects / 'hyprpaper.conf').read_text())

    def test_failed_ipc_preserves_state_and_old_renderer(self):
        result = self.run_script(self.image, FAIL_SET='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.effects / '.wallpaper_current').read_text(), 'original image')
        self.assertFalse((self.effects / 'hyprpaper/DP-1.conf').exists())
        self.assertFalse(any(call[0] in ('wallust', 'pkill') for call in self.calls()))

    def test_invalid_paths_and_monitors_are_rejected(self):
        for filename in ('bad,name.png', 'bad\nname.png'):
            image = self.home / filename
            image.touch()
            self.assertNotEqual(self.run_script(image).returncode, 0)
        self.assertNotEqual(self.run_script(self.image, '../invalid').returncode, 0)
        self.assertNotEqual(self.run_script(self.home / 'missing.png').returncode, 0)

    @unittest.skipUnless(shutil.which('magick'), 'ImageMagick is required for GIF conversion')
    def test_gif_is_converted_to_a_persistent_still_image(self):
        image = self.home / 'animated.gif'
        subprocess.run(['magick', '-size', '1x1', 'xc:red', str(image)], check=True)
        result = self.run_script(image)
        self.assertEqual(result.returncode, 0, result.stderr)
        snapshot = self.effects / 'hyprpaper/DP-1.wallpaper'
        self.assertTrue(snapshot.read_bytes().startswith(b'\x89PNG'))
        self.assertEqual((self.home / '.config/rofi/.current_wallpaper').resolve(), snapshot)
        self.assertFalse(list(self.effects.glob('.converted.*')))

    def test_monitor_snapshots_survive_reusing_effect_output(self):
        self.assertEqual(self.run_script('--effect', self.image, 'DP-1').returncode, 0)
        self.image.write_text('different effect')
        self.assertEqual(self.run_script('--effect', self.image, 'DP-2').returncode, 0)
        self.assertEqual((self.effects / 'hyprpaper/DP-1.wallpaper').read_text(), 'new image')
        self.assertEqual((self.effects / 'hyprpaper/DP-2.wallpaper').read_text(), 'different effect')

    def test_missing_wallust_still_applies_image(self):
        (self.bin / 'wallust').unlink()
        result = self.run_script(self.image)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('install Wallust', result.stderr)
        self.assertTrue((self.effects / 'hyprpaper/DP-1.conf').is_file())

    def test_wallust_failure_does_not_reload_incomplete_colors(self):
        result = self.run_script(self.image, FAIL_WALLUST='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn(['hyprctl', 'reload', 'config-only'], self.calls())

    def test_startup_starts_daemon_and_uses_existing_image(self):
        result = self.run_script('--startup', NO_DAEMON='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(['hyprpaper'], self.calls())
        self.assertIn(['wallust', 'run', str(self.effects / '.wallpaper_current'), '-s'], self.calls())
        self.assertFalse(any(call[1:3] == ['hyprpaper', 'wallpaper'] for call in self.calls()))

    def test_unavailable_daemon_does_not_replace_state(self):
        result = self.run_script(self.image, FAIL_READY='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(any(call[0] in ('wallust', 'pkill') for call in self.calls()))

    def test_startup_failure_shows_daemon_log(self):
        log = self.home / f'hyprpaper-{os.getuid()}.log'
        log.write_text('Config has errors: broken include')
        result = self.run_script('--startup', FAIL_READY='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('broken include', result.stderr)

    @unittest.skipUnless(shutil.which('hyprpaper'), 'Hyprpaper is required for its real config parser')
    def test_saved_include_passes_real_hyprpaper_parser(self):
        self.assertEqual(self.run_script(self.image).returncode, 0)
        config = self.config / 'hyprpaper.conf'
        config.write_text((ROOT / 'hyprpaper.conf').read_text().replace('~/.config/hypr', str(self.config)))
        result = subprocess.run([shutil.which('hyprpaper'), '-c', str(config)],
                                env=dict(self.env, WAYLAND_DISPLAY='nonexistent-test-display'),
                                capture_output=True, text=True, timeout=5)
        output = result.stdout + result.stderr
        self.assertNotIn('Config has errors', output)
        self.assertIn('source: parsing file', output)

    def test_random_handles_spaces_and_empty_directories(self):
        result = self.run_script(self.image.parent, name='UserScripts/WallpaperRandom.sh')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(['wallust', 'run', str(self.image), '-s'], self.calls())
        empty = self.home / 'empty'
        empty.mkdir()
        result = self.run_script(empty, name='UserScripts/WallpaperRandom.sh')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('No images found', result.stderr)


if __name__ == '__main__':
    unittest.main()
