.PHONY: app run test clean

app:
	./scripts/build_app.sh

run:
	swift run AllApp

test:
	swift test

clean:
	rm -rf .build dist
