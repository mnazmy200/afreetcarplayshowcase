// Tapping the add-on in Firefox's menu opens its page in a tab (full screen, easier on a phone than a popup).
browser.browserAction.onClicked.addListener(() => browser.tabs.create({ url: browser.runtime.getURL("app.html") }));
