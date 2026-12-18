#!/usr/bin/bash
EXECDIR="/usr/bin"
VHISTORY='./video_history.m3u'
MHISTORY='./music_history.txt'
AUDIOPLAYER=('mpv' '--no-video' '--display-tags=Title,Artist,Duration,Volume')
MSHUFFLE='--shuffle'
MLOOP='--loop-playlist'
PREFRES=480
VIDEOPLAYER=('vlc' '--play-and-exit' '--preferred-resolution' "$PREFRES")
VSHUFFLE='--random'
VLOOP='--loop'
TEMPDIR='./.tmp'

cmd=("fzf" "--algo=v2" '--preview' 'bat --color=always {}')
walker="--walker="
shuffle='false'
last='false'
queue='false'
skipsearch='false'
novideo='false'
tempurl='false'

TEMPFILE=''

loop='false'
leavehistory='true'


usage() { echo "Usage: $0 [-sfFdtxXlhq] [-r dir] [-p path_to_play] [-uU url]" 1>&2; exit 1; } 

echo "$0"
if [[ "$0" == "$EXECDIR/msrch.sh" || "$0" == "$EXECDIR/msrch" || "$0" == 'msrch' ]] ; then
    novideo='true'
    HISTORY="$MHISTORY"
else
    HISTORY="$VHISTORY"
fi

while getopts "stfFdr:p:xXu:U:qlh" flag; do
    case "${flag}" in
        s) shuffle='true' ;;
        t) last='true' ; leavehistory='false' ;;
        f) walker+=',file' ;;
        F) walker+=',hidden' ;;
        d) walker+=',dir' ;;
        r) cmd+=("--walker-root=$OPTARG") ;;
        p) skipsearch='true' ; FILE="$OPTARG" ;;
        x) novideo='true' ;;
        X) novideo='false' ;;
        u) skipsearch='true' ; URL="$OPTARG" ;;
        U) skipsearch='true' ; URL="$OPTARG" ; tempurl='true' ;;
        l) loop='true' ;;
        h) leavehistory='false' ;;
        q) mkdir -p "$TEMPDIR"
            if [[ -z "$TEMPFILE" ]] ; then
                queue='true'
                TEMPFILE=$(mktemp --suffix='.m3u' "$TEMPDIR/plist.XXXXXXXXX") || exit 1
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
                    FILE=$( realpath "$FILE" )
                    dir=$( dirname "$FILE" )
                    if [[ "$FILE" == *.txt || "$FILE" == *.m3u ]] ; then
                        while read fline ; do
                            echo "$dir/$fline" >> "$TEMPFILE"
                        done <"$FILE"
                    else echo "$FILE" >> "$TEMPFILE" ; fi
                else
                    break
                fi
            done
            FILE="$TEMPFILE"
            [[ -s "$FILE" ]] || exit 1
        else
            FILE="$("${cmd[@]}")"
        fi
    fi
fi

if ${novideo} ; then
    cmd=("${AUDIOPLAYER[@]}")
    SHUFFLE="$MSHUFFLE"
    LOOP="$MLOOP"
else
    cmd=("${VIDEOPLAYER[@]}")
    SHUFFLE="$VSHUFFLE"
    LOOP="$VLOOP"
fi
if [[ -n ${URL} ]] ; then  
    download=('yt-dlp' '-f' 'bv*+ba/b') # '--downloader' 'ffmpeg')
    if ${novideo} ; then download+=('-x') ; fi
    download+=("$URL")
    if ${tempurl} ; then
        download+=('-o' '-')
        cmd+=('-')
        if ${novideo} ; then
            "${download[@]}" | "${cmd[@]}"
        else
            "${download[@]}" | "${cmd[@]}" 2> /dev/null
        fi
    else
        mkdir -p "$TEMPDIR"
        download+=('--no-simulate' '--print' 'after_move:filepath' '-o' "$TEMPDIR/%(id)s.%(ext)s")
        rm -f "$TEMPFILE"
        TEMPFILE=$( "${download[@]}" ) || exit 1
        trap "rm -f $TEMPFILE ; exit 0" EXIT INT QUIT
        echo "$TEMPFILE"
        cmd+=("$TEMPFILE")
        if ${novideo} ; then
            "${cmd[@]}" 
        else
            "${cmd[@]}" 2> /dev/null
        fi
        rm -f "$TEMPFILE"
    fi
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
