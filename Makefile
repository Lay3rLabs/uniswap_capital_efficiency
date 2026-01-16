# Required
RPC_URL ?=
POOL_ID ?=
TOKEN0 ?=
TOKEN1 ?=

query:
ifndef RPC_URL
	$(error RPC_URL is required)
endif
ifndef POOL_ID
	$(error POOL_ID is required)
endif
ifndef TOKEN0
	$(error TOKEN0 is required)
endif
ifndef TOKEN1
	$(error TOKEN1 is required)
endif
	forge script script/QueryV4Pool.s.sol:QueryV4EfficiencyMulti \
		--rpc-url $(RPC_URL) \
		--sig "run(bytes32,address,address)" \
		$(POOL_ID) $(TOKEN0) $(TOKEN1)
