#!/bin/bash

# --- CONFIGURATION: COLORS ---
COLOR_DISCONNECTED='#655b53' 
COLOR_BATTERY_90='#ebdbb2'
COLOR_BATTERY_80='#a89985'
COLOR_BATTERY_70='#448488'
COLOR_BATTERY_60='#83a597'
COLOR_BATTERY_50='#b16185'
COLOR_BATTERY_LOW='#BF616A'

# --- CONFIGURATION: ICONS ---
ICON_SMARTPHONE=''
ICON_TABLET=''

# --- FUNCTIONS ---

get_color() {
    case $1 in
        9* | 100) echo "$COLOR_BATTERY_90" ;;
        8*)       echo "$COLOR_BATTERY_80" ;;
        7*)       echo "$COLOR_BATTERY_70" ;;
        6*)       echo "$COLOR_BATTERY_60" ;;
        5*)       echo "$COLOR_BATTERY_50" ;;
        *)        echo "$COLOR_BATTERY_LOW" ;;
    esac
}

get_device_type() {
    # Check config file to see if device is defined as a tablet
    local id=$1
    local config_file="$HOME/.config/kdeconnect/trusted_devices"
    local type="phone"
    
    if [ -f "$config_file" ]; then
        type_found=$(awk -v id="[$id]" '$0==id {found=1} found && /^type=/ {print $0; exit} /^\[/ && $0!=id {found=0}' "$config_file")
        if [[ "$type_found" == *"tablet"* ]]; then
            type="tablet"
        fi
    fi
    
    if [ "$type" == "tablet" ]; then
        echo "$ICON_TABLET"
    else
        echo "$ICON_SMARTPHONE"
    fi
}

get_status() {
    # 1. Get Device IDs using CLI (More reliable detection)
    REACHABLE_DEVICES=$(kdeconnect-cli -l --id-only)
    TRUSTED_DEVICES=$(kdeconnect-cli -a --id-only)

    if [ -z "$TRUSTED_DEVICES" ]; then
	if [ "$1" == "rich" ]; then
        	echo "<span foreground=\"$COLOR_DISCONNECTED\">No Device</span>"
	else
		echo "No Device"
	fi
	exit 0
    fi

    # Loop through trusted devices
    while IFS= read -r dev_id; do
        if [ -n "$dev_id" ]; then
            dev_icon=$(get_device_type "$dev_id")

            # Check if this trusted device is reachable
	    if echo "$REACHABLE_DEVICES" | grep -q "$dev_id"; then
                
                # 2. Get Battery using QDBUS (More reliable data than text parsing)
                # This returns a pure integer (e.g. "85") or "-1"
                bat_percent=$(qdbus org.kde.kdeconnect "/modules/kdeconnect/devices/$dev_id/battery" org.kde.kdeconnect.device.battery.charge 2>/dev/null)

                if [ -n "$bat_percent" ] && [ "$bat_percent" -ge 0 ]; then
		    
		    if [ "$1" == "rich" ]; then
                    	color=$(get_color "$bat_percent")
                    	echo "<span foreground=\"$color\">$dev_icon $bat_percent%</span>"
                    else
			echo "$dev_icon $bat_percent%"
		    fi
		else
                    # Device is connected but battery packet hasn't arrived yet
                    if [ "$1" == "rich" ]; then
		    	echo "<span foreground=\"$COLOR_DISCONNECTED\">$dev_icon ...</span>"
                    else
			echo "$dev_icon ..."
		    fi
		fi
            else
                # Disconnected
                if [ "$1" == "rich" ]; then
		    echo "<span foreground=\"$COLOR_DISCONNECTED\">$dev_icon 󰂃</span>"
            	else
		    echo "$dev_icon 󰂃"
		fi
	    fi
        fi
    done <<< "$TRUSTED_DEVICES"
}

send_ring() {
    local devices=$(kdeconnect-cli -a --id-only)
    while IFS= read -r dev_id; do
        if [ -n "$dev_id" ]; then
            kdeconnect-cli -d "$dev_id" --ring > /dev/null 2>&1
        fi
    done <<< "$devices"
}

case "$1" in
    ring) send_ring ;;
    battery) get_status "rich" ;;
    battery-plain) get_status "plain" ;;
esac
