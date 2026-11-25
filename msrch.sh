#!/usr/bin/env bash
EXECDIR="$HOME/scripts"

cmd=("fzf" "--algo=v2")
walker="--walker="
shuffle='false'
last='false'
count=1
skipsearch='false'
novideo='false'

TEMPDIR='./.tmp'
TEMPFILE=''

loop='false'
leavehistory='true'

HISTORY='./video_history.m3u'

usage() { echo "Usage: [-sfdtxlh] [-r dir] [-p video] [-u url] [-q queue_size]\n" 1>&2; exit 1; } 

if [[ "$0" == "$EXECDIR/msrch.sh" ]] ; then
    novideo='true'
    HISTORY='./music_history.txt'
fi

while getopts "stfdr:p:xu:q:lh" flag; do
    case "${flag}" in
        s) shuffle='true' ;;
        t) last='true' ; leavehistory='false' ;;
        f) walker+=',file' ;;
        d) walker+=',dir' ;;
        r) cmd+=("--walker-root=$OPTARG") ;;
        p) skipsearch='true' ; FILE="$OPTARG" ;;
        x) novideo='true' ;;
        u) skipsearch='true' ; URL="$OPTARG" ;;
        l) loop='true' ;;
        h) leavehistory='false' ;;
        q) mkdir -p "$TEMPDIR"
            if [[ -z "$TEMPFILE" ]] ; then
                count=$(( "$OPTARG" ))
                if [[ $count -ne 1 ]] ; then
                    TEMPFILE=$(mktemp --suffix='.m3u' "$TEMPDIR/plist.XXXXXXXXX")
                    trap "rm -f $TEMPFILE ; exit 0" EXIT INT QUIT
                fi
            fi
            ;;
        :)  
            printf 'Err: -%s requires $OPTARG\n' "$OPTARG" >&2
            exit 2 ;;
        \?) 
            printf 'Err: invalid $OPTARG -%s\n' "$OPTARG" >&2
            exit 2 ;;
        *) usage ;;
    esac
done

if [[ "$skipsearch" == "false" ]] ; then
    if [[ "$last" == "true" ]] ; then
        FILE="$(tail "$HISTORY" -n1)"
    else
        if [[ "$walker" == "--walker=" ]] ; then walker+='file,dir' ; fi
        cmd+=("$walker")
        if [[ $count -ne 1 ]] ; then
            if [[ $count -gt 1 ]] ; then
                for _ in $(seq 1 $count) ; do
                    FILE="$("${cmd[@]}")"
                    if [[ -n "$FILE" ]] ; then 
                        FILE=$(realpath "$FILE")
                        echo "$FILE" >> "$TEMPFILE"
                    else
                        break
                    fi
                done
            else
                while : ; do
                    FILE="$("${cmd[@]}")"
                    if [[ -n "$FILE" ]] ; then 
                        FILE=$(realpath "$FILE")
                        echo "$FILE" >> "$TEMPFILE"
                    else
                        break
                    fi
                done
            fi
            FILE="$TEMPFILE"
        else
            FILE="$("${cmd[@]}")"
        fi
    fi
fi

if ${novideo} ; then PLAYER='mpv' ; cmd=("$PLAYER" "--no-video" "--display-tags=Title,Artist,Duration,Volume") 
else
    PLAYER='vlc'
    cmd=("$PLAYER" "--play-and-exit")
fi
if [[ -n ${URL} ]] ; then  
    download=('yt-dlp' '-o' '-' '--downloader' 'ffmpeg' '-f' '"bv+ba/b"') 
    if ${novideo} ; then download+=('-x') ; fi
    download+=($URL)
    "${download[@]}" | "${cmd[@]}"
    exit 0
fi

if ${shuffle} ; then cmd+=("--shuffle") ; fi
if ${loop} ; then cmd+=("--loop-playlist") ; fi

if [[ -n $FILE ]]; then
    if [[ $FILE == *.txt ]]; then
        cmd+=("--playlist=$FILE")
    else
        echo "playing: $FILE"
        cmd+=("$FILE")
    fi;
    if "${cmd[@]}" ; then if [[ "$leavehistory" == "true" ]] ; then 
        if [[ $count -eq 1 ]] ; then
            echo "$FILE" >> "$HISTORY" 
        else
            cat "$TEMPFILE" >> "$HISTORY"
        fi
    fi
fi
fi

rm -f "$TEMPFILE"
