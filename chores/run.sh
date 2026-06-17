#!/bin/sh

name="${1:?}"
script="${2:?}"
shift 2

"$script" "$@" 2>&1 | tee -a "/var/log/${name}.log" /proc/1/fd/1
