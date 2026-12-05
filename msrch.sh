#!/usr/bin/env bash
EXECDIR="$HOME/scripts"
VHISTORY='./video_history.m3u'
MHISTORY='./music_history.txt'
AUDIOPLAYER=('mpv' '--no-video' '--display-tags=Title,Artist,Duration,Volume')
VIDEOPLAYER=('vlc' '--play-and-exit')
VSHUFFLE='--random'
MSHUFFLE='--shuffle'
VLOOP='--loop'
MLOOP='--loop-playlist'
TEMPDIR='./.tmp'

cmd=("fzf" "--algo=v2")
walker="--walker="
shuffle='false'
last='false'
queue='false'
skipsearch='false'
novideo='false'

TEMPFILE=''

loop='false'
leavehistory='true'


usage() { echo "Usage: $0 [-sfdtxlhq] [-r dir] [-p path_to_play] [-u url]" 1>&2; exit 1; } 

if [[ "$0" == "$EXECDIR/msrch.sh" ]] ; then
    novideo='true'
    HISTORY="$MHISTORY"
    SHUFFLE="$MSHUFFLE"
    LOOP="$MLOOP"
else
    HISTORY="$VHISTORY"
    SHUFFLE="$VSHUFFLE"
    LOOP="$VLOOP"
fi

while getopts "stfdr:p:xu:qlh" flag; do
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
                queue='true'
                TEMPFILE=$(mktemp --suffix='.m3u' "$TEMPDIR/plist.XXXXXXXXX")
                trap "rm -f $TEMPFILE ; exit 0" EXIT INT QUIT
            fi
            ;;
        :)  
            printf 'Err: -%s requires $OPTARG\n' "$OPTARG" >&2
            exit 2 ;;
        \?) 
            printf 'Err: invalid $OPTARG -%s\n' "$OPTARG" >&2
            usage 
            exit 2 ;;
    esac
done

if [[ "$skipsearch" == "false" ]] ; then
    if [[ "$last" == "true" ]] ; then
        FILE="$(tail "$HISTORY" -n1)"
    else
        if [[ "$walker" == "--walker=" ]] ; then walker+='file,dir' ; fi
        cmd+=("$walker")
        if [[ "$queue" == 'true' ]] ; then
            while : ; do
                FILE="$("${cmd[@]}")"
                if [[ -n "$FILE" ]] ; then 
                    FILE=$(realpath "$FILE")
                    echo "$FILE" >> "$TEMPFILE"
                else
                    break
                fi
            done
            FILE="$TEMPFILE"
        else
            FILE="$("${cmd[@]}")"
        fi
    fi
fi

if ${novideo} ; then cmd=("${AUDIOPLAYER[@]}") 
else
    cmd=("${VIDEOPLAYER[@]}")
fi
if [[ -n ${URL} ]] ; then  
    download=('yt-dlp' '-o' '-' '--downloader' 'ffmpeg' '-f' 'bv*+ba/b') 
    cmd+=('-')
    if ${novideo} ; then download+=('-x') ; fi
    download+=('--' $URL)
    "${download[@]}" | "${cmd[@]}"
    exit 0
fi

if ${shuffle} ; then cmd+=("$SHUFFLE") ; fi
if ${loop} ; then cmd+=("$LOOP") ; fi

if [[ -n $FILE ]]; then
    if [[ $FILE == *.txt ]]; then
        cmd+=("--playlist=$FILE")
    else
        echo "playing: $FILE"
        cmd+=("$FILE")
    fi
    if ${novideo} ; then
        "${cmd[@]}" 
        result=$?
    else
        "${cmd[@]}" 2> /dev/null
        result=$?
    fi
    if [[ $result -eq 0 ]] ; then 
        if [[ "$leavehistory" == "true" ]] ; then 
            if [[ "$queue" == 'false' ]] ; then
                echo "$FILE" >> "$HISTORY" 
            else
                cat "$TEMPFILE" >> "$HISTORY"
            fi
        fi
    fi
fi

rm -f "$TEMPFILE"
