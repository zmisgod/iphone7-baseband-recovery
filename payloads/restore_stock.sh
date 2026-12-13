#!/bin/sh
set -e

launchctl bootout system/com.apple.mobileactivationd 2>/dev/null || true
if mount | grep -q ' on /Applications/Setup.app '; then
    umount /Applications/Setup.app
fi
if mount | grep -q ' on /usr/libexec '; then
    umount /usr/libexec
fi
launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.mobileactivationd.plist
launchctl kickstart system/com.apple.mobileactivationd
killall cfprefsd 2>/dev/null || true
killall Setup 2>/dev/null || true
launchctl kickstart -k system/com.apple.SpringBoard
sleep 4
launchctl print system/com.apple.mobileactivationd | head -18
launchctl print system/com.apple.SpringBoard | head -18
