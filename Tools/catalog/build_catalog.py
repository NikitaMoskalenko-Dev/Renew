"""Writes Resources/catalog.json. Run from the Renew folder: python3 Tools/catalog/build_catalog.py Resources/catalog.json

Prices are typical list prices and drift; check them before each release. A missing currency means
the price is left for the user to type.
"""
import json, sys
M, Y = "monthly", "yearly"
def svc(id, name, cat, plans, url=None, aliases=()):
    d = {"id": id, "name": name, "category": cat, "aliases": [name.lower(), *aliases]}
    if url: d["manageURL"] = url
    d["plans"] = [{"name": n, "period": p, "prices": pr} for n, p, pr in plans]
    return d
def usd(x): return {"USD": x}
S = [
 # Video
 svc("netflix","Netflix","video",[("Standard with ads",M,{"USD":"7.99","GBP":"5.99","EUR":"5.99"}),("Standard",M,{"USD":"17.99","GBP":"12.99","EUR":"13.99"}),("Premium",M,{"USD":"24.99","GBP":"18.99","EUR":"19.99"})],"https://www.netflix.com/youraccount"),
 svc("youtube-premium","YouTube Premium","video",[("Individual",M,{"USD":"13.99","GBP":"12.99","EUR":"12.99"}),("Family",M,{"USD":"22.99","GBP":"19.99","EUR":"23.99"})],"https://www.youtube.com/paid_memberships",("youtube",)),
 svc("disney-plus","Disney+","video",[("Standard with ads",M,usd("9.99")),("Premium",M,usd("15.99")),("Standard",M,{"GBP":"5.99","EUR":"9.99"})],"https://www.disneyplus.com/account",("disney plus","disney")),
 svc("hulu","Hulu","video",[("With ads",M,usd("9.99")),("No ads",M,usd("18.99"))],"https://secure.hulu.com/account"),
 svc("max","HBO Max","video",[("Basic with ads",M,usd("10.99")),("Standard",M,usd("18.49")),("Premium",M,usd("22.99"))],"https://auth.hbomax.com/subscription",("max","hbo")),
 svc("prime-video","Prime Video","video",[("Standalone",M,{"USD":"8.99","GBP":"5.99","EUR":"8.99"})],"https://www.amazon.com/gp/video/settings",("amazon prime video",)),
 svc("apple-tv","Apple TV","video",[("Monthly",M,{"USD":"12.99","GBP":"8.99","EUR":"9.99"})],None,("apple tv+","apple tv plus")),
 svc("paramount-plus","Paramount+","video",[("Essential",M,usd("7.99")),("Premium",M,usd("12.99"))],"https://www.paramountplus.com/account/",("paramount plus",)),
 svc("peacock","Peacock","video",[("Premium",M,usd("10.99")),("Premium Plus",M,usd("16.99"))],"https://www.peacocktv.com/account"),
 svc("crunchyroll","Crunchyroll","video",[("Fan",M,usd("7.99")),("Mega Fan",M,usd("11.99"))],"https://www.crunchyroll.com/account/membership"),
 svc("espn-plus","ESPN+","video",[("Monthly",M,usd("11.99"))],None,("espn",)),
 svc("dazn","DAZN","video",[("Monthly",M,{"USD":"24.99","GBP":"14.99","EUR":"29.99"})],"https://www.dazn.com/myaccount"),
 svc("mubi","MUBI","video",[("Monthly",M,{"USD":"14.99","GBP":"12.99","EUR":"12.99"})],"https://mubi.com/account"),
 svc("discovery-plus","discovery+","video",[("With ads",M,usd("5.99")),("Ad-free",M,usd("9.99"))],None,("discovery plus",)),
 svc("youtube-tv","YouTube TV","video",[("Base plan",M,usd("82.99"))],"https://tv.youtube.com/settings"),
 svc("sling","Sling TV","video",[("Orange or Blue",M,usd("45.99"))],"https://www.sling.com/my-account"),
 svc("now-tv","NOW","video",[("Entertainment",M,{"GBP":"9.99"})],"https://www.nowtv.com/gb/my-account",("now tv",)),
 svc("britbox","BritBox","video",[("Monthly",M,usd("8.99"))],None),
 svc("twitch","Twitch Turbo","video",[("Monthly",M,usd("11.99"))],"https://www.twitch.tv/subscriptions",("twitch",)),
 # Music & audio
 svc("spotify","Spotify","music",[("Individual",M,{"USD":"11.99","GBP":"11.99","EUR":"10.99"}),("Duo",M,{"USD":"16.99","GBP":"16.99","EUR":"14.99"}),("Family",M,{"USD":"19.99","GBP":"19.99","EUR":"17.99"}),("Student",M,{"USD":"5.99","GBP":"5.99","EUR":"5.99"})],"https://www.spotify.com/account/overview/"),
 svc("apple-music","Apple Music","music",[("Individual",M,{"USD":"10.99","GBP":"10.99","EUR":"10.99"}),("Family",M,{"USD":"16.99","GBP":"16.99","EUR":"16.99"}),("Student",M,{"USD":"5.99","GBP":"5.99","EUR":"5.99"})]),
 svc("youtube-music","YouTube Music","music",[("Individual",M,{"USD":"10.99","GBP":"10.99","EUR":"10.99"})],"https://www.youtube.com/paid_memberships"),
 svc("amazon-music","Amazon Music Unlimited","music",[("Individual, Prime members",M,usd("10.99")),("Individual",M,usd("11.99"))],"https://www.amazon.com/music/settings",("amazon music",)),
 svc("tidal","TIDAL","music",[("Individual",M,{"USD":"10.99","GBP":"10.99","EUR":"10.99"})],"https://account.tidal.com/subscription"),
 svc("deezer","Deezer","music",[("Premium",M,{"USD":"11.99","GBP":"11.99","EUR":"11.99"}),("Family",M,{"USD":"19.99","EUR":"19.99"})],"https://www.deezer.com/account/subscription"),
 svc("soundcloud","SoundCloud Go+","music",[("Monthly",M,usd("10.99"))],None,("soundcloud",)),
 svc("qobuz","Qobuz","music",[("Studio",M,{"USD":"12.99","EUR":"12.99"})],None),
 svc("pandora","Pandora","music",[("Plus",M,usd("4.99")),("Premium",M,usd("10.99"))],None),
 svc("audible","Audible","music",[("Premium Plus",M,{"USD":"14.95","GBP":"8.99","EUR":"9.95"})],"https://www.audible.com/account/overview"),
 svc("kindle-unlimited","Kindle Unlimited","music",[("Monthly",M,{"USD":"11.99","GBP":"9.49","EUR":"9.99"})],"https://www.amazon.com/kindle-dbs/ku/ku-central",("kindle",)),
 svc("storytel","Storytel","music",[("Unlimited",M,{"EUR":"14.99"})],None),
 # Cloud
 svc("icloud","iCloud+","cloud",[("50 GB",M,{"USD":"0.99","GBP":"0.99","EUR":"0.99"}),("200 GB",M,{"USD":"2.99","GBP":"2.99","EUR":"2.99"}),("2 TB",M,{"USD":"9.99","GBP":"8.99","EUR":"9.99"}),("6 TB",M,{"USD":"29.99"}),("12 TB",M,{"USD":"59.99"})],None,("icloud",)),
 svc("apple-one","Apple One","cloud",[("Individual",M,{"USD":"19.95","GBP":"18.95","EUR":"19.95"}),("Family",M,{"USD":"25.95","GBP":"24.95","EUR":"25.95"}),("Premier",M,usd("37.95"))]),
 svc("google-one","Google One","cloud",[("100 GB",M,{"USD":"1.99","GBP":"1.59","EUR":"1.99"}),("2 TB",M,{"USD":"9.99","GBP":"7.99","EUR":"9.99"}),("AI Pro",M,usd("19.99"))],"https://one.google.com/storage",("google ai",)),
 svc("dropbox","Dropbox","cloud",[("Plus",M,{"USD":"11.99","GBP":"9.99","EUR":"11.99"}),("Essentials",M,usd("19.99"))],"https://www.dropbox.com/account/plan"),
 svc("microsoft-365","Microsoft 365","software",[("Personal",M,{"USD":"9.99","GBP":"8.99","EUR":"10.00"}),("Family",M,{"USD":"12.99","GBP":"10.99","EUR":"13.00"}),("Personal",Y,{"USD":"99.99","GBP":"89.99","EUR":"99.00"})],"https://account.microsoft.com/services",("office 365","microsoft 365")),
 svc("onedrive","OneDrive","cloud",[("Standalone 100 GB",M,{"USD":"1.99","GBP":"1.99","EUR":"2.00"})],"https://account.microsoft.com/services"),
 svc("proton","Proton","cloud",[("Unlimited",M,{"USD":"12.99","EUR":"12.99"}),("Mail Plus",M,{"USD":"4.99","EUR":"4.99"})],"https://account.proton.me/dashboard",("proton mail","protonmail","proton vpn")),
 svc("backblaze","Backblaze","cloud",[("Personal Backup",M,usd("9.00"))],None),
 svc("pcloud","pCloud","cloud",[("Premium 500 GB",M,{"USD":"4.99","EUR":"4.99"})],None),
 # Software & AI
 svc("chatgpt","ChatGPT","software",[("Plus",M,{"USD":"20.00","GBP":"20.00","EUR":"23.00"}),("Pro",M,usd("200.00"))],"https://chatgpt.com/#settings/Subscription",("openai",)),
 svc("claude","Claude","software",[("Pro",M,{"USD":"20.00","GBP":"18.00","EUR":"18.00"}),("Max",M,usd("100.00"))],"https://claude.ai/settings/billing",("anthropic",)),
 svc("gemini","Google AI Pro","software",[("Monthly",M,usd("19.99"))],"https://one.google.com/storage",("gemini",)),
 svc("perplexity","Perplexity Pro","software",[("Monthly",M,usd("20.00"))],None,("perplexity",)),
 svc("github-copilot","GitHub Copilot","software",[("Pro",M,usd("10.00"))],"https://github.com/settings/billing",("copilot",)),
 svc("adobe-cc","Adobe Creative Cloud","software",[("Pro, all apps",M,usd("69.99")),("Photography",M,usd("19.99"))],"https://account.adobe.com/plans",("adobe",)),
 svc("adobe-photoshop","Adobe Photoshop","software",[("Single app",M,usd("22.99"))],"https://account.adobe.com/plans",("photoshop",)),
 svc("adobe-lightroom","Adobe Lightroom","software",[("1 TB",M,usd("11.99"))],"https://account.adobe.com/plans",("lightroom",)),
 svc("adobe-acrobat","Adobe Acrobat Pro","software",[("Monthly",M,usd("29.99"))],"https://account.adobe.com/plans",("acrobat",)),
 svc("canva","Canva Pro","software",[("Monthly",M,usd("15.00")),("Yearly",Y,usd("120.00"))],"https://www.canva.com/settings/billing-and-plans",("canva",)),
 svc("notion","Notion","software",[("Plus",M,usd("12.00"))],"https://www.notion.so/my-account"),
 svc("figma","Figma","software",[("Professional",M,usd("20.00"))],None),
 svc("grammarly","Grammarly","software",[("Pro",M,usd("30.00"))],"https://account.grammarly.com/subscription"),
 svc("1password","1Password","software",[("Individual",M,usd("2.99")),("Families",M,usd("4.99"))],"https://my.1password.com/profile",("1 password",)),
 svc("bitwarden","Bitwarden","software",[("Premium",Y,usd("10.00"))],None),
 svc("nordvpn","NordVPN","software",[("Basic",M,usd("12.99"))],"https://my.nordaccount.com/dashboard/",("nord vpn",)),
 svc("expressvpn","ExpressVPN","software",[("Monthly",M,usd("12.95"))],"https://www.expressvpn.com/subscriptions",("express vpn",)),
 svc("surfshark","Surfshark","software",[("Starter",M,usd("15.45"))],None),
 svc("todoist","Todoist","software",[("Pro",M,usd("5.00"))],None),
 svc("evernote","Evernote","software",[("Personal",M,usd("14.99"))],None),
 svc("setapp","Setapp","software",[("Mac",M,usd("9.99"))],"https://my.setapp.com/subscription"),
 svc("duolingo","Duolingo","software",[("Super",M,usd("12.99")),("Super",Y,usd("84.00"))],None,("duolingo super",)),
 svc("linkedin","LinkedIn Premium","software",[("Career",M,usd("39.99"))],"https://www.linkedin.com/premium/manage",("linkedin",)),
 svc("zoom","Zoom Workplace Pro","software",[("Monthly",M,usd("15.99"))],"https://zoom.us/billing",("zoom",)),
 svc("slack","Slack Pro","software",[("Per user",M,usd("8.75"))],None,("slack",)),
 svc("cleanmymac","CleanMyMac","software",[("Yearly",Y,usd("39.95"))],None),
 # Games
 svc("xbox-game-pass","Xbox Game Pass","games",[("Ultimate",M,{"USD":"29.99","GBP":"22.99","EUR":"26.99"}),("Premium",M,usd("14.99")),("PC",M,usd("16.49"))],"https://account.microsoft.com/services",("game pass","xbox")),
 svc("playstation-plus","PlayStation Plus","games",[("Essential",M,{"USD":"9.99","GBP":"6.99","EUR":"8.99"}),("Extra",M,{"USD":"14.99","GBP":"10.99","EUR":"13.99"}),("Premium",M,{"USD":"17.99","GBP":"13.49","EUR":"16.99"})],"https://www.playstation.com/acct/management",("ps plus","playstation")),
 svc("nintendo-switch-online","Nintendo Switch Online","games",[("Individual",Y,{"USD":"19.99","GBP":"17.99","EUR":"19.99"}),("Expansion Pack",Y,usd("49.99"))],None,("nintendo",)),
 svc("apple-arcade","Apple Arcade","games",[("Monthly",M,{"USD":"6.99","GBP":"6.99","EUR":"6.99"})]),
 svc("ea-play","EA Play","games",[("Monthly",M,usd("5.99")),("Pro",M,usd("16.99"))],None),
 svc("ubisoft-plus","Ubisoft+","games",[("Premium",M,usd("17.99"))],None,("ubisoft",)),
 svc("google-play-pass","Google Play Pass","games",[("Monthly",M,usd("4.99"))],None),
 svc("discord-nitro","Discord Nitro","games",[("Nitro",M,usd("9.99")),("Nitro Basic",M,usd("2.99"))],"https://discord.com/settings/subscriptions",("discord","nitro")),
 svc("geforce-now","GeForce NOW","games",[("Performance",M,usd("9.99")),("Ultimate",M,usd("19.99"))],None),
 # News & reading
 svc("nytimes","The New York Times","news",[("Digital",M,usd("25.00")),("All Access",M,usd("25.00"))],"https://myaccount.nytimes.com",("new york times","nytimes","nyt")),
 svc("wsj","The Wall Street Journal","news",[("Digital",M,usd("38.99"))],None,("wall street journal","wsj")),
 svc("washington-post","The Washington Post","news",[("Digital",M,usd("12.00"))],None,("washington post",)),
 svc("economist","The Economist","news",[("Digital",M,usd("22.00"))],None,("economist",)),
 svc("financial-times","Financial Times","news",[("Standard Digital",M,{"USD":"45.00","GBP":"35.00"})],None,("ft",)),
 svc("bloomberg","Bloomberg","news",[("Digital",M,usd("34.99"))],None),
 svc("the-athletic","The Athletic","news",[("Monthly",M,usd("9.99"))],None,("athletic",)),
 svc("apple-news","Apple News+","news",[("Monthly",M,{"USD":"12.99","GBP":"12.99"})],None,("apple news",)),
 svc("medium","Medium","news",[("Member",M,usd("5.00"))],"https://medium.com/me/settings/membership"),
 svc("guardian","The Guardian","news",[("All-access digital",M,{"GBP":"12.00","USD":"15.00","EUR":"15.00"})],"https://manage.theguardian.com",("guardian",)),
 svc("substack","Substack","news",[("Paid newsletter",M,usd("8.00"))],"https://substack.com/account"),
 # Fitness & health
 svc("strava","Strava","fitness",[("Monthly",M,{"USD":"11.99","GBP":"8.99","EUR":"10.99"}),("Yearly",Y,{"USD":"79.99","GBP":"59.99","EUR":"74.99"})],"https://www.strava.com/account"),
 svc("apple-fitness","Apple Fitness+","fitness",[("Monthly",M,{"USD":"9.99","GBP":"9.99","EUR":"9.99"})],None,("fitness+",)),
 svc("peloton","Peloton App","fitness",[("App One",M,usd("12.99")),("App+",M,usd("24.00"))],"https://members.onepeloton.com/preferences/subscriptions",("peloton",)),
 svc("fitbit","Fitbit Premium","fitness",[("Monthly",M,usd("9.99"))],None,("fitbit",)),
 svc("whoop","WHOOP","fitness",[("One",Y,usd("199.00"))],None),
 svc("oura","Oura Membership","fitness",[("Monthly",M,{"USD":"5.99","GBP":"5.99","EUR":"5.99"})],"https://membership.ouraring.com",("oura",)),
 svc("myfitnesspal","MyFitnessPal Premium","fitness",[("Monthly",M,usd("19.99"))],None,("myfitnesspal",)),
 svc("headspace","Headspace","fitness",[("Monthly",M,usd("12.99")),("Yearly",Y,usd("69.99"))],None),
 svc("calm","Calm","fitness",[("Yearly",Y,usd("69.99"))],None),
 svc("garmin-connect","Garmin Connect+","fitness",[("Monthly",M,usd("6.99"))],None,("garmin",)),
 # Everyday
 svc("amazon-prime","Amazon Prime","other",[("Monthly",M,{"USD":"14.99","GBP":"8.99","EUR":"8.99"}),("Yearly",Y,{"USD":"139.00","GBP":"95.00","EUR":"89.90"})],"https://www.amazon.com/gp/primecentral",("prime",)),
 svc("walmart-plus","Walmart+","other",[("Monthly",M,usd("12.95"))],None),
 svc("costco","Costco Membership","other",[("Gold Star",Y,usd("65.00"))],None,("costco",)),
 svc("uber-one","Uber One","other",[("Monthly",M,usd("9.99"))],None,("uber",)),
 svc("dashpass","DashPass","other",[("Monthly",M,usd("9.99"))],None,("doordash",)),
 svc("instacart-plus","Instacart+","other",[("Monthly",M,usd("9.99"))],None,("instacart",)),
 svc("x-premium","X Premium","other",[("Premium",M,usd("8.00"))],None,("twitter",)),
 svc("telegram-premium","Telegram Premium","other",[("Monthly",M,usd("4.99"))],None,("telegram",)),
 svc("snapchat-plus","Snapchat+","other",[("Monthly",M,usd("3.99"))],None,("snapchat",)),
 svc("tinder","Tinder","other",[("Gold",M,usd("24.99"))],None),
 svc("patreon","Patreon","other",[("Membership",M,usd("5.00"))],"https://www.patreon.com/settings/memberships"),
]
ids=[s["id"] for s in S]; assert len(ids)==len(set(ids))
json.dump({"version":1,"note":"Typical list prices, mid-2026. Check before release; users can always change the price.","services":S}, open(sys.argv[1],"w"), ensure_ascii=False, indent=1)
print(len(S),"services")
