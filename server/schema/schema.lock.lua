-- ORM schema 基线：上一次确认过的结构，由 ./bin/skyext schema accept 写入。
-- 不要手改；schema check 用它判断新 schema 还能不能读旧文档。
--
-- retired 记的是删过的名字。删字段只是不再读它，值一直躺在库里，
-- 所以这些名字不能再用，否则旧值会被当成新值读出来。
return {
	retired = {
		fields = {},
		types = {},
	},
	types = {
		entity_operation_message = {
			cmd = {
				type = "string",
			},
			key = {
				type = "string",
			},
			payload = {
				type = "string",
			},
			target_id = {
				type = "integer",
			},
			target_type = {
				type = "string",
			},
		},
		entity_operation_receipt = {
			input = {
				type = "string",
			},
			key = {
				type = "string",
			},
			result = {
				type = "string",
			},
		},
		entity_operations = {
			outbox = {
				key = "string",
				type = "map",
				value = "entity_operation_message",
			},
			pending_count = {
				type = "integer",
			},
			receipts = {
				key = "string",
				type = "map",
				value = "entity_operation_receipt",
			},
		},
		player = {
			_version = {
				type = "integer",
			},
			battle = {
				type = "integer",
			},
			classic = {
				type = "integer",
			},
			coins = {
				type = "integer",
			},
			created = {
				type = "integer",
			},
			day = {
				type = "integer",
			},
			equipped = {
				type = "integer",
			},
			games = {
				type = "integer",
			},
			kills = {
				type = "integer",
			},
			login = {
				type = "integer",
			},
			name = {
				type = "string",
			},
			operations = {
				type = "entity_operations",
			},
			owned = {
				type = "integer",
			},
			pending = {
				type = "string",
			},
			rid = {
				type = "integer",
			},
		},
	},
}
