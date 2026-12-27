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
