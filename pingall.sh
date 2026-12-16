#!/bin/sh
RED=$'\e[0;31m'
NC=$'\e[0m'
awk '{print $1}' < "$HOME/list.txt" | while read ip; do
    if ping -c1 $ip >/dev/null 2>&1; then
        echo $ip IS UP
    else
        echo $ip ${RED}IS DOWN${NC}
    fi
done
