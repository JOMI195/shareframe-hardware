# The Wi-Fi driver loader: at boot, and the reload the mode manager asks for when the chip stops joining.
load ../../support/common

setup() {
	sf_setup
	mkdir -p "$T/net" "$T/rfkill/rfkill0"
	echo 1 > "$T/rfkill/rfkill0/soft"
	stub rmmod "rm -rf '$T/net/wlan0'"
	# The interface appears with the driver unless the chip stays dead.
	stub modprobe "[ -f '$T/dead' ] || mkdir -p '$T/net/wlan0'"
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

@test "reload: unloads the driver, then loads it again with the radio unblocked" {
	mkdir "$T/net/wlan0"
	run "$S6/load-brcmfmac" reload
	assert_success
	run cat "$CALLS"
	assert_output "rmmod brcmfmac
rmmod brcmutil
modprobe brcmfmac
iw dev wlan0 set power_save off"
	assert_equal "$(cat "$T/rfkill/rfkill0/soft")" 0
}

@test "reload: fails when wlan0 does not come back" {
	touch "$T/dead"
	run "$S6/load-brcmfmac" reload
	assert_failure
}
