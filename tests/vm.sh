#!/usr/bin/env bash
set -euo pipefail
action=$1
shift
for os in "$@"; do
	case $os in
	windows) vm=doui-win dir=~/VMs/doui-windows ;;
	linux) vm=doui-linux dir=~/VMs/doui-linux ;;
	*)
		echo "unknown vm: $os"
		exit 1
		;;
	esac
	status=$(osascript -e "tell application \"UTM\" to get status of virtual machine \"$vm\"")
	if [ "$action" = start ]; then
		if [ "$status" = started ]; then
			echo "$vm already running"
			continue
		fi
		osascript -e "tell application \"UTM\" to start virtual machine \"$vm\""
		echo "$vm starting"
	else
		if [ "$status" = stopped ]; then
			echo "$vm already stopped"
			continue
		fi
		ssh_vm() { ssh -i ~/.ssh/doui_win -o BatchMode=yes -o ConnectTimeout=5 "doui@$(cat "$dir/ip")" "$@"; }
		if [ "$os" = windows ]; then ssh_vm 'shutdown /s /t 0' || true; else ssh_vm 'sudo -n poweroff' || true; fi
		echo "$vm shutting down"
	fi
done
