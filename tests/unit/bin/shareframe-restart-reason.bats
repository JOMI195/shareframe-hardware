# Why the board stops: said by whoever restarts it, else worked out from what is pending.
load ../../support/common

setup() {
	sf_setup
	export DATA_DIR="$T/data" RUN_DIR="$T/run" TRYBOOT_FLAG="$T/tryboot"
	mkdir -p "$DATA_DIR"
	quiet_stub date 'echo 10000'
}

@test "a named reason wins" {
	shareframe-restart-reason set weekly
	touch "$TRYBOOT_FLAG"
	run shareframe-restart-reason stop
	assert_output weekly
}

@test "a staged update, then a remote command just marked, else somebody asked for it" {
	run shareframe-restart-reason stop
	assert_output requested
	echo 9900 > "$DATA_DIR/remote-reboot-at"
	run shareframe-restart-reason stop
	assert_output remote
	touch "$TRYBOOT_FLAG"
	run shareframe-restart-reason stop
	assert_output update
}

@test "an old, future or garbled remote mark is not this restart" {
	for mark in 9000 10500 garbage; do
		echo "$mark" > "$DATA_DIR/remote-reboot-at"
		run shareframe-restart-reason stop
		assert_output requested
	done
}

@test "a reason that is not a plain word is refused" {
	run shareframe-restart-reason set 'a b=c'
	assert_failure 2
	run shareframe-restart-reason stop
	assert_output requested
}
