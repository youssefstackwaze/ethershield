.PHONY: build test exploits before regression audit deploy demo resultats
build:        ; forge build
test:         ; forge test
exploits:     ; forge test --match-path 'test/exploits/*' -vv
regression:   ; forge test --no-match-path 'test/exploits/*'
# Les six proprietes doivent echouer sur les contrats vulnerables
before:       ; -FOUNDRY_PROFILE=before forge test
audit:        ; -slither . --config-file slither.config.json
deploy:       ; forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --unlocked --sender 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 --broadcast
demo:         ; ./script/demo.sh
resultats:    ; @./script/resultats.sh
