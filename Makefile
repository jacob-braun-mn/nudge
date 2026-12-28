.PHONY: build test install clean

build:
	mkdir -p build
	swiftc -O src/*.swift -o build/nudge

test:
	mkdir -p build
	swiftc src/Schedule.swift tests/main.swift -o build/tests
	./build/tests

install: build
	mkdir -p $(HOME)/.local/bin
	install -m 755 build/nudge $(HOME)/.local/bin/nudge

clean:
	rm -rf build
