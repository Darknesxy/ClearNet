package com.clearnet.adshield.engine.filters

/**
 * Manages active filter lists and loads baseline ad/tracker domains.
 * Phase 2 uses a built-in baseline list; Phase 4 will sync versioned lists from the backend.
 */
class FilterListManager(private val ruleEngine: DomainRuleEngine) {

    private val defaultAdAndTrackerDomains = listOf(
        "doubleclick.net",
        "googlesyndication.com",
        "googleadservices.com",
        "adservice.google.com",
        "ads.facebook.com",
        "an.facebook.com",
        "pixel.facebook.com",
        "ads.twitter.com",
        "ads-api.twitter.com",
        "analytics.tiktok.com",
        "ads.tiktok.com",
        "app-measurement.com",
        "admob.com",
        "unityads.unity3d.com",
        "applovin.com",
        "vungle.com",
        "inmobi.com",
        "mopub.com",
        "chartboost.com",
        "scorecardresearch.com",
        "quantserve.com",
        "mixpanel.com",
        "segment.io",
        "branch.io"
    )

    fun loadDefaultLists() {
        ruleEngine.updateFilterListDomains(defaultAdAndTrackerDomains)
    }

    fun updateRules(allowlist: List<String>, blocklist: List<String>) {
        ruleEngine.updateAllowlist(allowlist)
        ruleEngine.updateCustomBlocklist(blocklist)
    }
}
