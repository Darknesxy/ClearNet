package com.clearnet.adshield.engine.filters

import java.util.concurrent.ConcurrentHashMap

enum class RuleDecision {
    ALLOW,
    BLOCK,
    DEFAULT
}

/**
 * Evaluates domain names against Allowlist -> Custom Blocklist -> Active Filter Lists.
 * Supports exact and parent-domain (subdomain) matching.
 */
class DomainRuleEngine {
    private val allowlist = ConcurrentHashMap.newKeySet<String>()
    private val customBlocklist = ConcurrentHashMap.newKeySet<String>()
    private val filterListDomains = ConcurrentHashMap.newKeySet<String>()

    fun updateAllowlist(domains: Collection<String>) {
        allowlist.clear()
        domains.mapNotNull { normalize(it) }.forEach { allowlist.add(it) }
    }

    fun updateCustomBlocklist(domains: Collection<String>) {
        customBlocklist.clear()
        domains.mapNotNull { normalize(it) }.forEach { customBlocklist.add(it) }
    }

    fun updateFilterListDomains(domains: Collection<String>) {
        filterListDomains.clear()
        domains.mapNotNull { normalize(it) }.forEach { filterListDomains.add(it) }
    }

    fun evaluate(domain: String): RuleDecision {
        val normalized = normalize(domain) ?: return RuleDecision.ALLOW
        if (matchesSet(normalized, allowlist)) return RuleDecision.ALLOW
        if (matchesSet(normalized, customBlocklist)) return RuleDecision.BLOCK
        if (matchesSet(normalized, filterListDomains)) return RuleDecision.BLOCK
        return RuleDecision.DEFAULT
    }

    private fun matchesSet(domain: String, set: Set<String>): Boolean {
        if (set.isEmpty()) return false
        var current: String? = domain
        while (current != null) {
            if (set.contains(current)) return true
            val dotIndex = current.indexOf('.')
            current = if (dotIndex != -1 && dotIndex + 1 < current.length) {
                current.substring(dotIndex + 1)
            } else {
                null
            }
        }
        return false
    }

    private fun normalize(domain: String): String? {
        val trimmed = domain.trim().lowercase().trimEnd('.')
        return if (trimmed.isEmpty()) null else trimmed
    }
}
