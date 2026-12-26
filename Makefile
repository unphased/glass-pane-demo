# make: Mac app + simulator app.  make run: open the Mac app.
APP=GlassPaneDemo
all: mac sim
test: all
mac:
	mkdir -p build/mac/$(APP).app/Contents/MacOS build/mac/$(APP).app/Contents/Resources
	xcrun -sdk macosx metal -mmacosx-version-min=26.0 -fmetal-math-mode=fast Glass.metal -o build/mac/$(APP).app/Contents/Resources/default.metallib
	xcrun -sdk macosx swiftc -O -parse-as-library -target arm64-apple-macos26.0 App.swift -o build/mac/$(APP).app/Contents/MacOS/$(APP)
	cp Info.plist build/mac/$(APP).app/Contents/
	codesign -fs - build/mac/$(APP).app
sim:
	mkdir -p build/sim/$(APP).app
	xcrun -sdk iphonesimulator metal -mios-simulator-version-min=26.0 Glass.metal -o build/sim/$(APP).app/default.metallib
	xcrun -sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator App.swift -o build/sim/$(APP).app/$(APP)
	cp Info.plist build/sim/$(APP).app/
	codesign -fs - build/sim/$(APP).app
run: mac
	open build/mac/$(APP).app
.PHONY: all test mac sim run
