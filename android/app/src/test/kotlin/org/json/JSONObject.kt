package org.json

class JSONObject {
    private val map: MutableMap<String, Any?>

    constructor() {
        this.map = mutableMapOf()
    }

    constructor(jsonStr: String) {
        this.map = mutableMapOf()
        // Simple regex/substring parser for flat key-values in tests
        val trimmed = jsonStr.trim().removeSurrounding("{", "}").trim()
        if (trimmed.isNotEmpty()) {
            val pairs = trimmed.split(",")
            for (pair in pairs) {
                val kv = pair.split(":")
                if (kv.size == 2) {
                    val k = kv[0].trim().removeSurrounding("\"")
                    val rawV = kv[1].trim()
                    val v: Any? = when {
                        rawV == "null" -> null
                        rawV == "true" -> true
                        rawV == "false" -> false
                        rawV.startsWith("\"") && rawV.endsWith("\"") -> rawV.removeSurrounding("\"")
                        rawV.toLongOrNull() != null -> rawV.toLong()
                        rawV.toIntOrNull() != null -> rawV.toInt()
                        else -> rawV
                    }
                    map[k] = v
                }
            }
        }
    }

    fun put(name: String, value: Int): JSONObject {
        map[name] = value
        return this
    }

    fun put(name: String, value: Long): JSONObject {
        map[name] = value
        return this
    }

    fun put(name: String, value: Boolean): JSONObject {
        map[name] = value
        return this
    }

    fun put(name: String, value: Double): JSONObject {
        map[name] = value
        return this
    }

    fun put(name: String, value: Any?): JSONObject {
        map[name] = value
        return this
    }

    fun getString(name: String): String = map[name]?.toString() ?: throw RuntimeException("Missing $name")
    fun getInt(name: String): Int = (map[name] as? Number)?.toInt() ?: map[name].toString().toInt()
    fun getLong(name: String): Long = (map[name] as? Number)?.toLong() ?: map[name].toString().toLong()
    fun getBoolean(name: String): Boolean = map[name] as? Boolean ?: map[name].toString().toBoolean()

    fun optString(name: String, fallback: String): String {
        val v = map[name]
        return if (v == null || v == NULL) fallback else v.toString()
    }

    fun has(name: String): Boolean = map.containsKey(name)
    fun isNull(name: String): Boolean = map[name] == null || map[name] == NULL

    override fun toString(): String {
        val entries = map.entries.joinToString(",") { (k, v) ->
            val vStr = when (v) {
                null, NULL -> "null"
                is String -> "\"$v\""
                else -> v.toString()
            }
            "\"$k\":$vStr"
        }
        return "{$entries}"
    }

    companion object {
        @JvmField
        val NULL = Any()
    }
}

class JSONArray {
    private val list: MutableList<Any?>

    constructor() {
        this.list = mutableListOf()
    }

    constructor(jsonStr: String) {
        this.list = mutableListOf()
        val trimmed = jsonStr.trim().removeSurrounding("[", "]").trim()
        if (trimmed.isNotEmpty()) {
            // Split by objects {...}
            var depth = 0
            var start = 0
            for (i in trimmed.indices) {
                if (trimmed[i] == '{') depth++
                else if (trimmed[i] == '}') {
                    depth--
                    if (depth == 0) {
                        val objStr = trimmed.substring(start, i + 1).trim().removePrefix(",").trim()
                        list.add(JSONObject(objStr))
                        start = i + 1
                    }
                }
            }
        }
    }

    fun put(value: Any?): JSONArray {
        list.add(value)
        return this
    }

    fun length(): Int = list.size

    fun getJSONObject(index: Int): JSONObject {
        val item = list[index]
        return item as? JSONObject ?: JSONObject(item.toString())
    }

    override fun toString(): String {
        return "[" + list.joinToString(",") { it.toString() } + "]"
    }
}
