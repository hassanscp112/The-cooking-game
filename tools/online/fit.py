"""Fits add-on 3.1.0 to Godot 4.8, which moved GodotApp.java in its Android build template; the add-on gives up without it.
get.sh runs it once:  python3 fit.py android_export_plugin.gd"""
import sys

text = open(sys.argv[1]).read()
old = '\t\t\treturn build_dir.path_join(dir)\n\treturn ""\n'
if text.count(old) != 1:
    sys.exit("The add-on changed: look at _java_dir in android_export_plugin.gd")
new = old.replace('\treturn ""\n', '''\tif FileAccess.file_exists(build_dir.path_join("dataLib/src/main/java/com/godot/game/GodotApp.java")):
\t\treturn build_dir.path_join("src/main/java/com/godot/game")
\treturn ""
''')
open(sys.argv[1], "w").write(text.replace(old, new))
