check: ;
	pre-commit run --all-files

test: ;
	npx --yes bats@1.13.0 --print-output-on-failure tests

commit: ;
	git add -A
	git commit
	git pull
	git push
