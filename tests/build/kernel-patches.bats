# The kernel patches still apply to the kernel the image builds. Needs the Buildroot tree;
# without it these skip, and fail under ./test.sh build --strict.
load ../support/common

setup() {
	host_setup
	local ver
	ver="$(sed -n 's/^BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE="\(.*\)"$/\1/p' "$SRC"/br2-external/configs/buildroot-rpi0w.conf)"
	LINUX="$SRC/build/buildroot/output/build/linux-$ver"
	if [ -z "$ver" ] || [ ! -d "$LINUX" ]; then
		[ "${STRICT:-0}" = 1 ] && fail "no kernel tree under build/buildroot"
		skip "no Buildroot kernel tree"
	fi
}

@test "the image's kernel patches are in the tree it builds" {
	for p in "$SRC"/br2-external/patches/linux/*.patch; do
		run git -C "$LINUX" apply --check --reverse "$p"
		assert_success "$(basename "$p")"
	done
}

@test "the kernel is built without jump labels" {
	run grep -x '# CONFIG_JUMP_LABEL is not set' "$LINUX/.config"
	assert_success
}

# Without this channel the display app switches the panel board on at once, which resets some frames.
@test "the panel's power pin is a PWM channel with the clock the display app counts on" {
	grep -qx 'CONFIG_PWM_BCM2835=y' "$LINUX/.config" || fail "no PWM driver in the kernel"
	bin="$SRC/build/buildroot/output/host/bin"
	"$bin/dtc" -q -@ -I dts -O dtb -o "$T/o.dtbo" "$SRC/br2-external/board/raspberrypi0w/overlays/spi0-spidev.dts"
	"$bin/fdtoverlay" -i "$LINUX/arch/arm/boot/dts/broadcom/bcm2835-rpi-zero-w.dtb" -o "$T/merged.dtb" "$T/o.dtbo"
	pwm=/soc/pwm@7e20c000
	pin=/soc/gpio@7e200000/panel_power_pin
	assert_equal "$("$bin/fdtget" "$T/merged.dtb" $pwm status)" okay
	assert_equal "$("$bin/fdtget" "$T/merged.dtb" $pwm assigned-clock-rates)" 50000000
	assert_equal "$("$bin/fdtget" "$T/merged.dtb" $pwm pinctrl-0)" "$("$bin/fdtget" "$T/merged.dtb" $pin phandle)"
	assert_equal "$("$bin/fdtget" "$T/merged.dtb" $pin brcm,pins)" 18
	assert_equal "$("$bin/fdtget" "$T/merged.dtb" $pin brcm,function)" 2
}
