single_node = true
-- Let local control listeners bind unused loopback ports, including in parallel test runs.
gm_http_port = 0
metrics_http_port = 0
cluster_node_name = "pebble"
log_config = {{name="console"}}
log_level = 3
-- One Mongo instance, two logical DBs: game data and SkyExt's operation journal.
local connection = {host="$MONGO_HOST",port=$MONGO_PORT}
mongo_config = {
    pebble = {
        connections=4, cfg=connection,
        collections={
            player={indexes={
                {"rid",unique=true},
                {"operations.pending_count"},
                {{classic=-1}, "rid"},
                {{battle=-1}, "rid"},
            }},
            guests={indexes={{"rid",unique=true}}},
            counters={},
            coin_transactions={indexes={{"rid","created"}}},
            recharge_orders={indexes={{"rid","created"}}},
            match_records={indexes={{"rid","created"}}},
        },
    },
    entity = {connections=2,cfg=connection,collections={entity_msg={},entity_msg_seq={},entity_operation_receipt={}}},
}
entity_types = {
    player = {
        handler="server.player", db_name="pebble", db_coll="player", id_field="rid",
        auto_create=false, operations_field="operations", agent_count=4, unload_delay=120,
    },
}
