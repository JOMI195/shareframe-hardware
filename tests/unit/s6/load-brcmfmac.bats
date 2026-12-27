# The Wi-Fi driver loader: at boot, and the reload the mode manager asks for when the chip stops joining.
load ../../support/common

setup() {
	sf_setup
	mkdir -p "$T/net" "$T/rfkill/rfkill0"
	echo 1 > "$T/rfkill/rfkill0/soft"
	export MODULE_DIR="$T/module"
	mkdir -p "$MODULE_DIR"
	# As in the kernel: a module others hold does not unload.
	stub rmmod '[ -d "$MODULE_DIR/$1" ] && [ ! -f "$MODULE_DIR/$1/busy" ] || exit 1
[ -z "$(ls "$MODULE_DIR/$1/holders")" ] || exit 1
rm -rf "$MODULE_DIR/$1" "$NET_DIR/wlan0" "$MODULE_DIR"/*/holders/"$1"'
	# The interface appears with the driver unless the chip stays dead.
	stub modprobe "mkdir -p '$MODULE_DIR/brcmutil/holders/brcmfmac' '$MODULE_DIR/brcmfmac/holders'
[ -f '$T/dead' ] || mkdir -p '$T/net/wlan0' '$MODULE_DIR/brcmfmac/holders/brcmfmac_wcc' '$MODULE_DIR/brcmfmac_wcc/holders'"
	quiet_stub sleep 'exit 0'
	stub iw
	export NET_DIR="$T/net" RFKILL_DIR="$T/rfkill" CONSOLE=/dev/null
}

@test "boot: loads the driver once and leaves it when wlan0 appears" {
	run "$S6/load-brcmfmac"
	assert_success
	assert_called 'modprobe brcmfmac'
	assert_called 'iw dev wlan0 set power_save off'
	refute_called rmmod
	assert_equal "$(cat "$T/rfkill/rfkill0/soft")" 0
}

@test "boot: a board without the chip still succeeds" {
	touch "$T/dead"
	run "$S6/load-brcmfmac"
	assert_success
	assert_called 'rmmod brcmfmac'
	refute_called iw
}

@test "boot: a radio that refuses power save off still counts as loaded" {
	stub iw 'exit 1'
	export CONSOLE="$T/console"
	run "$S6/load-brcmfmac"
	assert_success
	refute_called rmmod
	assert_file_contains "$CONSOLE" 'could not turn power save off'
}

@test "reload: unloads the vendor module, then the driver, then loads it again with the radio unblocked" {
	modprobe brcmfmac
	touch "$MODULE_DIR/brcmfmac/first-load"
	run "$S6/load-brcmfmac" reload
	assert_success
	assert_file_not_exists "$MODULE_DIR/brcmfmac/first-load"
	assert_dir_exists "$MODULE_DIR/brcmfmac"
	assert_called 'iw dev wlan0 set power_save off'
	assert_equal "$(cat "$T/rfkill/rfkill0/soft")" 0
}

@test "reload: fails when the driver does not unload, and still leaves it loaded" {
	modprobe brcmfmac
	touch "$MODULE_DIR/brcmfmac/busy"
	export CONSOLE="$T/console"
	run "$S6/load-brcmfmac" reload
	assert_failure
	assert_file_contains "$CONSOLE" 'did not unload'
	assert_equal "$(grep -c '^modprobe brcmfmac' "$CALLS")" 2
}

@test "reload: fails when wlan0 does not come back" {
	touch "$T/dead"
	run "$S6/load-brcmfmac" reload
	assert_failure
}
