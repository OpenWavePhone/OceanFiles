#!/bin/bash
# test-trash.sh: openwave-trash with a home folder and Android's storage of its own. OPENWAVE_TRASH names a compiled one.
. "$(dirname "$0")/../../../scripts/tests/checks.sh"
. "$root/scripts/tests/target.sh"
trash=${OPENWAVE_TRASH:-}
if [[ -z $trash ]]; then
    trash=$work/openwave-trash
    compile "$trash" "gio-2.0 gio-unix-2.0" -Wall -Wextra -Werror "$root/OceanLauncher/OceanFiles/openwave-trash.c"
fi
user=/Data/Users/tester home=$work/home android=$work/android
files=$home/.local/share/Trash/files info=$home/.local/share/Trash/info
mkdir -p "$home"/{Pictures,AndroidData} "$android/DCIM"

# helper HOME ACTION RECORD...: what it answers is in "answer", with its exit code in the last line
helper()
{
    local code=0
    printf '%s\0' "${@:3}" | timeout 60 bwrap --unshare-user --tmpfs / --ro-bind "$sysroot" "$sysroot" --ro-bind "$trash" /trash \
        --bind "$home" "$user" --bind "$android" "$user/AndroidData" --proc /proc --dev /dev -- /trash "$1" "$2" > answer || code=$?
    echo "code $code" >> answer
}
answers() { printf '%b\n' "${@//\//%2F}" "code 0" | diff - answer; } # LINE...: a slash is written as %2F in them
fails() { cat answer; [[ $(cut -f 1 answer) == $'ERR\ncode 0' ]]; }

photo=$home/Pictures/'a b.jpg' place=$user/Pictures/a%20b.jpg
put "$photo" picture
helper "$user" trash "$user/Pictures/a b.jpg"
check "trash: takes a picture" answers "OK\ta%20b.jpg\t$place"
check "trash: the picture is gone from its folder" absent "$photo"
check "trash: the picture is in the trash" same "$(cat "$files/a b.jpg")" picture
check "trash: says where the picture was" same "$(head -n 2 "$info/a b.jpg.trashinfo")" $'[Trash Info]\n'"Path=$place"
check "trash: says when it was deleted" grep -qE '^DeletionDate=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}$' "$info/a b.jpg.trashinfo"
put "$photo" second
helper "$user" trash "$user/Pictures/a b.jpg"
check "trash: a second picture of the same name gets another one" answers "OK\ta%20b%20%282%29.jpg\t$place"
check "trash: the first picture is still the same" same "$(cat "$files/a b.jpg" "$files/a b (2).jpg")" picturesecond
helper "$user" restore "a b.jpg" "$user/Pictures/elsewhere.jpg"
check "restore: only puts a picture where it was" eval 'fails && absent "$home/Pictures/elsewhere.jpg"'
helper "$user" restore "a b.jpg" "$user/Pictures/a b.jpg"
check "restore: gives a picture back" answers "OK\ta%20b.jpg\t$place"
check "restore: the picture is in its folder again" same "$(cat "$photo")" picture
check "restore: the trash has neither the picture nor its note" eval 'absent "$files/a b.jpg" && absent "$info/a b.jpg.trashinfo"'
helper "$user" restore "a b (2).jpg" "$user/Pictures/a b.jpg"
check "restore: refuses to replace a picture" fails
check "restore: both pictures are still there" same "$(cat "$photo" "$files/a b (2).jpg")" picturesecond

shot=$android/DCIM/shot.png
head -c 300000 /dev/urandom > "$shot"
cp "$shot" original
touch -d @1000000000 "$shot"
helper "$user" trash "$user/AndroidData/DCIM/shot.png"
check "android: takes a picture from the other storage" answers "OK\tshot.png\t$user/AndroidData/DCIM/shot.png"
check "android: the picture is gone from there" absent "$shot"
check "android: the trash has all of it" cmp original "$files/shot.png"
check "android: the picture keeps its time" same "$(stat -c %Y "$files/shot.png")" 1000000000
mode=$(stat -c %a "$files/shot.png")
helper "$user" restore shot.png "$user/AndroidData/DCIM/shot.png"
check "android: gives the picture back" answers "OK\tshot.png\t$user/AndroidData/DCIM/shot.png"
check "android: all of it is back" cmp original "$shot"
check "android: others may read the picture there, but not in the trash" same "$mode $(stat -c %a "$shot")" "600 644"
check "android: the trash doesn't have it any more" absent "$files/shot.png"

put "$home/Pictures/notes.txt" keep
put "$home/.private/s.jpg" keep
mkdir "$home/Pictures/folder.jpg"
ln -s "$user/.private/s.jpg" "$home/Pictures/link.jpg"
ln -s "$user/.private" "$home/Pictures/dirlink"
for name in Pictures/notes.txt .private/s.jpg Pictures/link.jpg Pictures/dirlink/s.jpg Pictures/folder.jpg Pictures/../.private/s.jpg \
    missing.jpg ../../../etc/x.jpg; do
    helper "$user" trash "$user/$name"
    check "refuses: $name" fails
done
helper "$user" trash /etc/x.jpg "$user/Pictures/notes.txt" "$user/Pictures/a b.jpg"
check "refuses: goes on with the next one" same "$(cut -f 1 answer)" $'ERR\nERR\nOK\ncode 0'
check "refuses: the other files are still there" same "$(cat "$home/.private/s.jpg" "$home/Pictures/notes.txt")" keepkeep
check "refuses: the links and the folder are still there" eval '[[ -L $home/Pictures/link.jpg && -L $home/Pictures/dirlink && -d $home/Pictures/folder.jpg ]]'
put "$home/Pictures/a.jpg" keep
for name in /Data/Users/.x "$user/Pictures" /; do
    helper "$name" trash "$user/Pictures/a.jpg" 2> errors
    check "refuses: $name as the home folder" same "$(cat answer)$(cut -c 1-21 errors)" "code 2usage: openwave-trash"
done
mv "$home/.local/share/Trash" "$home/Elsewhere"
ln -s "$user/Elsewhere" "$home/.local/share/Trash"
helper "$user" trash "$user/Pictures/a.jpg" 2> errors
check "refuses: a trash that is a link" eval 'same "$(cat answer)" "code 1" && holds errors "cannot open the Trash"'
check "refuses: the picture is still there" same "$(cat "$home/Pictures/a.jpg")" keep
finish
