"""
Room 206 - Multi-Provider Aggregator & Server Merger
Integrates:
1. MovieBox (Primary high-speed HD/4K multi-dub engine)
2. Dramachi (Asian dramas, anime, and movies)
3. 4KHDHub (4K/UHD releases)
4. 5MovieRulz (Telugu, Hindi, Tamil, Malayalam & Hollywood movies)
5. AnimeWorld India (watchanimeworld.one - Multi-server Hindi/Telugu/Tamil/English anime)
6. Toonstream (toonstream.love - Anime & classic series/movies)
7. HiAnime / Aniwatch (hianime.biz.pl)
8. Animerulz (animerulz.com.in)
9. AnimeKai (animekai.to)
10. Dead Toons India (deadtoons.co)
11. Animelok / AnimeCat / AnimeFrenzy / AnimeDubPro / Anix
"""

import re
import asyncio
import logging
import urllib.parse
from typing import List, Dict, Any, Optional
import httpx
from bs4 import BeautifulSoup

from app.client import MovieBoxClient, clean_title, is_excluded_kids_or_serial

logger = logging.getLogger("room206.providers")

# Cached full WatchAnimeWorld catalog index (all movies & series from sitemaps)
ANIMEWORLD_INDEX_CACHE: List[dict] = []
ANIMEWORLD_INDEX_TIME: float = 0.0
ANIMEWORLD_INDEX_TTL: float = 1800.0  # 30 minutes


async def get_animeworld_full_index(http_client: httpx.AsyncClient) -> List[dict]:
    """Fetch and cache every movie & series listed in watchanimeworld.one sitemaps."""
    import time
    global ANIMEWORLD_INDEX_CACHE, ANIMEWORLD_INDEX_TIME
    now = time.time()
    if ANIMEWORLD_INDEX_CACHE and (now - ANIMEWORLD_INDEX_TIME < ANIMEWORLD_INDEX_TTL):
        return ANIMEWORLD_INDEX_CACHE

    sitemap_urls = [
        ("https://watchanimeworld.one/movies-sitemap.xml", False),
        ("https://watchanimeworld.one/series-sitemap1.xml", True),
        ("https://watchanimeworld.one/series-sitemap2.xml", True),
    ]

    async def fetch_sm(sm_url: str, is_series: bool):
        try:
            r = await http_client.get(sm_url, headers=BROWSER_HEADERS, timeout=6.0, follow_redirects=True)
            if r.status_code != 200:
                return []
            locs = re.findall(r"<loc>(.*?)</loc>", r.text)
            out = []
            for loc in locs:
                if "/movies/" not in loc and "/series/" not in loc:
                    continue
                slug = loc.rstrip("/").rsplit("/", 1)[-1]
                if not slug or slug in ("movies", "series"):
                    continue
                raw_title = slug.replace("-", " ").title()
                year = extract_year_from_text(raw_title, "")
                item = {
                    "id": f"animeworld_{urllib.parse.quote(loc, safe='')}",
                    "title": clean_title(raw_title),
                    "raw_title": raw_title,
                    "language_tag": "Telugu / Hindi / Tamil",
                    "poster_url": "",
                    "is_series": is_series,
                    "year": year,
                    "rating": "8.7",
                    "duration": "24m" if is_series else "",
                    "genres": ["Anime", "Animation"],
                    "description": "",
                    "provider": "AnimeWorld",
                    "source_url": loc,
                }
                if not is_excluded_kids_or_serial(item):
                    out.append(item)
            return out
        except Exception as e:
            logger.debug(f"AnimeWorld sitemap fetch error ({sm_url}): {e}")
            return []

    parts = await asyncio.gather(*[fetch_sm(u, s) for u, s in sitemap_urls], return_exceptions=True)
    items = []
    seen = set()
    for part in parts:
        if isinstance(part, list):
            for it in part:
                if it["id"] not in seen:
                    seen.add(it["id"])
                    items.append(it)
    if items:
        ANIMEWORLD_INDEX_CACHE = items
        ANIMEWORLD_INDEX_TIME = now
    return ANIMEWORLD_INDEX_CACHE


def merge_and_deduplicate_items(items: List[dict]) -> List[dict]:
    """
    Merge duplicate movies/series with the same normalized title across providers into ONE card
    with a unified `servers` list (Server 1, Server 2, ...).
    """
    merged_map: Dict[tuple, dict] = {}
    ordered_keys: List[tuple] = []

    for item in items:
        if not item or is_excluded_kids_or_serial(item):
            continue
        norm = normalize_merge_key(item.get("title") or item.get("raw_title") or "")
        if not norm:
            continue
        key = (norm, bool(item.get("is_series")))

        server_entry = {
            "server_label": "",
            "provider": item.get("provider", "MovieBox"),
            "id": item["id"],
            "language_tag": item.get("language_tag", ""),
            "raw_title": item.get("raw_title", ""),
        }

        if key not in merged_map:
            item_copy = dict(item)
            item_copy["servers"] = list(item.get("servers") or [server_entry])
            merged_map[key] = item_copy
            ordered_keys.append(key)
        else:
            existing = merged_map[key]
            for srv in (item.get("servers") or [server_entry]):
                if not any(s["id"] == srv["id"] for s in existing["servers"]):
                    existing["servers"].append(srv)
            if not existing.get("poster_url") and item.get("poster_url"):
                existing["poster_url"] = item["poster_url"]
            if not existing.get("year") and item.get("year"):
                existing["year"] = item["year"]
            if not existing.get("description") and item.get("description"):
                existing["description"] = item["description"]
            existing_genres = set(existing.get("genres") or [])
            for g in (item.get("genres") or []):
                if g and g not in existing_genres:
                    existing_genres.add(g)
            existing["genres"] = list(existing_genres)[:6]

    combined = []
    for key in ordered_keys:
        item = merged_map[key]
        for idx, srv in enumerate(item["servers"]):
            srv["server_label"] = f"Server {idx + 1}"
        combined.append(item)
    return combined

BROWSER_HEADERS = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36",
    "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
    "Accept-Language": "en-US,en;q=0.9",
}


def normalize_merge_key(title: str) -> str:
    """Normalize title for deduplicating same-name movies/series across multiple websites."""
    t = clean_title(title or "").lower()
    t = re.sub(r"\b(19|20)\d{2}\b", "", t)
    t = re.sub(r"\b(hindi|telugu|tamil|english|malayalam|kannada|dubbed|subbed|4k|1080p|720p|480p|hdrip|web-dl|bluray|full movie)\b", "", t)
    return re.sub(r"[^a-z0-9]", "", t)


def extract_year_from_text(text: str, default: str = "") -> str:
    for word in re.findall(r"\b(19[5-9]\d|20[0-3]\d)\b", text or ""):
        return word
    return default


def detect_language_tag(text: str) -> str:
    low = (text or "").lower()
    langs = [lang.title() for lang in ("telugu", "hindi", "tamil", "english", "malayalam", "kannada", "japanese", "korean") if lang in low]
    if len(langs) > 1:
        return "Multi Audio"
    return langs[0] if langs else ""


# ----------------- Dramachi Provider -----------------
class DramachiProvider:
    BASE_URL = "https://api.nodeobjects.com/"
    IMAGE_CDN = "https://static.nodeobjects.com/thumbnail/"

    def __init__(self, http_client: httpx.AsyncClient):
        self.http_client = http_client

    async def search(self, query: str, page: int = 1) -> List[dict]:
        try:
            url = f"{self.BASE_URL}?interface=search&q={urllib.parse.quote(query)}&filter=all&page={page}"
            res = await self.http_client.get(url, timeout=4.0)
            if res.status_code != 200:
                return []
            data = res.json()
            raw_items = data.get("data") or []
            results = []
            for item in raw_items:
                thumb = item.get("thumb") or ""
                poster_url = f"{self.IMAGE_CDN}{thumb}" if thumb else ""
                is_series = (item.get("content") or "").lower() in ["series", "tv", "drama"]
                title_id = str(item.get("id") or "")
                raw_title = item.get("title") or item.get("common_title") or "Unknown"
                formatted = {
                    "id": f"dramachi_{title_id}",
                    "title": clean_title(raw_title),
                    "raw_title": raw_title,
                    "poster_url": poster_url,
                    "is_series": is_series,
                    "year": str(item.get("year") or "")[:4],
                    "rating": "8.0",
                    "duration": "",
                    "genres": ["Drama", item.get("category") or "Cinema"],
                    "description": item.get("storyline") or "",
                    "language_tag": detect_language_tag(raw_title),
                    "provider": "Dramachi"
                }
                if not is_excluded_kids_or_serial(formatted):
                    results.append(formatted)
            return results
        except Exception as e:
            logger.debug(f"Dramachi search skipped: {e}")
            return []

    async def get_details(self, title_id: str) -> Optional[dict]:
        try:
            clean_id = title_id.replace("dramachi_", "")
            url = f"{self.BASE_URL}?interface=title_v2&id={clean_id}"
            res = await self.http_client.get(url, timeout=6.0)
            if res.status_code != 200:
                return None
            data = res.json()
            albums = data.get("album") or []
            album = albums[0] if isinstance(albums, list) and albums else (albums if isinstance(albums, dict) else {})

            thumb = album.get("thumb") or ""
            poster_url = f"{self.IMAGE_CDN}{thumb}" if thumb else ""

            seasons_data = data.get("seasons") or {}
            dubs = []
            if isinstance(seasons_data, dict):
                for s_key, group in seasons_data.items():
                    for v in (group.get("versions") or []):
                        v_name = v.get("version_name") or "Original"
                        rip = v.get("rip") or s_key
                        dubs.append({
                            "id": f"dramachi_{clean_id}::{rip}",
                            "subject_id": f"dramachi_{clean_id}::{rip}",
                            "language": v_name,
                            "raw_language": v_name,
                            "title": v_name,
                            "is_current": len(dubs) == 0
                        })

            if not dubs:
                dubs.append({
                    "id": f"dramachi_{clean_id}",
                    "subject_id": f"dramachi_{clean_id}",
                    "language": "Original Audio",
                    "raw_language": "Original",
                    "title": "Original Audio",
                    "is_current": True
                })

            is_series = (album.get("content") or "").lower() in ["series", "tv", "drama"]
            seasons = []
            if is_series and isinstance(seasons_data, dict):
                s_idx = 1
                for s_key in sorted(seasons_data.keys()):
                    versions = (seasons_data[s_key] or {}).get("versions") or []
                    rip = versions[0].get("rip") if versions else s_key
                    ep_list = []
                    try:
                        ep_url = f"{self.BASE_URL}?interface=eplist&season={urllib.parse.quote(str(rip))}&id={clean_id}"
                        ep_res = await self.http_client.get(ep_url, timeout=5.0)
                        if ep_res.status_code == 200:
                            ep_list = (ep_res.json() or {}).get("episode_list") or []
                    except Exception:
                        ep_list = []

                    ep_count = len(ep_list) if ep_list else int((seasons_data[s_key] or {}).get("total_episodes") or 12)
                    episodes = []
                    for ep_i in range(1, max(1, ep_count) + 1):
                        ep_title = (ep_list[ep_i - 1].get("title") if ep_i - 1 < len(ep_list) else None) or f"Episode {ep_i}"
                        episodes.append({"episode": ep_i, "title": ep_title})
                    seasons.append({"season": s_idx, "episodes": episodes})
                    s_idx += 1

            return {
                "id": f"dramachi_{clean_id}",
                "title": clean_title(album.get("title") or "Unknown"),
                "raw_title": album.get("title") or "Unknown",
                "is_series": is_series,
                "subject_type": 2 if is_series else 1,
                "year": str(album.get("year") or "")[:4],
                "duration": album.get("runtime") or "",
                "genres": [g.strip() for g in (album.get("genres") or "").split(",") if g.strip()],
                "description": album.get("storyline") or "",
                "director": album.get("director") or "",
                "stars": "",
                "rating": "8.2",
                "poster_url": poster_url,
                "seasons": seasons,
                "dubs": dubs,
                "active_dub_index": 0,
                "active_language": dubs[0]["language"],
                "provider": "Dramachi"
            }
        except Exception as e:
            logger.error(f"Dramachi get_details error: {e}")
            return None

    async def get_streams(self, target_id: str, season: int = 0, episode: int = 0) -> List[dict]:
        try:
            clean_id = target_id.replace("dramachi_", "")
            title_id, rip = clean_id.split("::") if "::" in clean_id else (clean_id, "hd Rip")

            ep_url = f"{self.BASE_URL}?interface=eplist&season={urllib.parse.quote(rip)}&id={title_id}"
            ep_res = await self.http_client.get(ep_url, timeout=6.0)
            if ep_res.status_code != 200:
                return []
            ep_data = ep_res.json()
            ep_list = ep_data.get("episode_list") or []
            if not ep_list:
                return []

            target_ep = ep_list[0]
            if episode > 1 and len(ep_list) >= episode:
                target_ep = ep_list[episode - 1]

            fid = target_ep.get("fid")
            disk = target_ep.get("disk") or "4"
            if not fid:
                return []

            file_url = f"{self.BASE_URL}?interface=getFile&fid={fid}&findex={disk}"
            file_res = await self.http_client.get(file_url, timeout=6.0)
            if file_res.status_code != 200:
                return []
            f_data = file_res.json()
            host = (f_data.get("hostInfo") or {}).get("host")
            file_info_list = f_data.get("fileInfo") or []
            if not host or not file_info_list:
                return []

            f_info = file_info_list[0]
            raw_stream_url = f_info.get("url", "").lstrip("/")
            full_stream_url = f"https://{host}/cdn/{raw_stream_url}"

            quality = target_ep.get("quality") or "1080p"
            return [{
                "quality": quality,
                "resolution": 1080 if "1080" in quality else (720 if "720" in quality else 540),
                "url": full_stream_url,
                "format": "MP4",
                "size_bytes": 0,
                "size_formatted": target_ep.get("size") or "HD",
                "codec": "h264",
                "source": "Dramachi CDN",
                "resource_id": str(fid)
            }]
        except Exception as e:
            logger.error(f"Dramachi get_streams error: {e}")
            return []


# ----------------- Generic WordPress / Anime / Movie Scraper -----------------
class GenericWebScraper:
    """
    Reusable async scraper for WordPress/Torofilm/Dooplay/Anime sites:
    4KHDHub, 5MovieRulz, WatchAnimeWorld, Toonstream, Animerulz, DeadToons, Animelok, AnimeCat, AnimeFrenzy, etc.
    Extracts rich metadata (genres, year, language, series flag) AND all embedded stream servers!
    """

    def __init__(
        self,
        http_client: httpx.AsyncClient,
        prefix: str,
        provider_name: str,
        base_urls: List[str],
        search_path: str = "?s={q}",
        default_genres: Optional[List[str]] = None,
        is_anime: bool = False,
    ):
        self.http_client = http_client
        self.prefix = prefix
        self.provider_name = provider_name
        self.base_urls = base_urls
        self.search_path = search_path
        self.default_genres = default_genres or ["Cinema"]
        self.is_anime = is_anime

    async def search(self, query: str) -> List[dict]:
        for base in self.base_urls:
            try:
                url = f"{base.rstrip('/')}/{self.search_path.format(q=urllib.parse.quote(query)).lstrip('/')}"
                res = await self.http_client.get(url, headers=BROWSER_HEADERS, timeout=4.0, follow_redirects=True)
                if res.status_code != 200:
                    continue
                soup = BeautifulSoup(res.text, "html.parser")
                results = []
                cards = soup.select("article, .post-item, .bsx, .animposx, .flw-item, .ml-item, .boxed, .result-item")
                for card in cards[:18]:
                    a_tag = card.select_one("h2 a, h3 a, .film-name a, a")
                    if not a_tag:
                        continue
                    href = a_tag.get("href") or ""
                    if href.startswith("/"):
                        href = base.rstrip("/") + href
                    title_elem = card.select_one(".tt, h2, h3, .title, .entry-title, .film-name a") or a_tag
                    title = title_elem.get_text(strip=True) if title_elem else ""
                    if not href or not title or len(title) < 2:
                        continue

                    img_tag = card.select_one("img")
                    poster = ""
                    if img_tag:
                        poster = img_tag.get("data-src") or img_tag.get("data-lazy-src") or img_tag.get("src") or ""
                        if poster.startswith("//"):
                            poster = "https:" + poster
                        elif poster.startswith("/"):
                            poster = base.rstrip("/") + poster

                    genre_els = card.select(".genres a, .genre, .cat-links a, .mta")
                    genres = [g.get_text(strip=True) for g in genre_els if g.get_text(strip=True)]
                    if not genres:
                        genres = list(self.default_genres)

                    is_series = (
                        "/series/" in href.lower()
                        or "/tvshows/" in href.lower()
                        or "season" in title.lower()
                        or bool(re.search(r"\bs0?\d+\b", title.lower()))
                        or (self.is_anime and "movie" not in title.lower() and "/movies/" not in href.lower())
                    )
                    year = extract_year_from_text(title, "")
                    lang_tag = detect_language_tag(title)
                    if self.provider_name == "AnimeWorld" and not lang_tag:
                        lang_tag = "Telugu / Hindi / Tamil"
                    elif self.is_anime and not lang_tag:
                        is_sub = bool(card.select_one(".tick-sub"))
                        is_dub = bool(card.select_one(".tick-dub"))
                        lang_tag = "Multi Audio" if (is_sub and is_dub) else ("Dubbed" if is_dub else "")

                    item = {
                        "id": f"{self.prefix}_{urllib.parse.quote(href, safe='')}",
                        "title": clean_title(title),
                        "raw_title": title,
                        "language_tag": lang_tag,
                        "poster_url": poster,
                        "is_series": is_series,
                        "year": year,
                        "rating": "8.5",
                        "duration": "24m" if (self.is_anime and is_series) else "",
                        "genres": genres[:5],
                        "description": "",
                        "provider": self.provider_name,
                        "source_url": href,
                    }
                    if not is_excluded_kids_or_serial(item):
                        results.append(item)
                if results:
                    return results
            except Exception as e:
                logger.debug(f"{self.provider_name} search error on {base}: {e}")
        return []


def _extract_servers_from_soup(soup: BeautifulSoup, page_url: str, provider_label: str) -> List[dict]:
    """Extract all embedded iframe servers and direct MP4/HLS links from a movie or episode page."""
    servers = []
    seen_urls = set()

    server_labels = []
    seen_labels = set()
    for li in soup.select("ul.aa-tbs-video > li, .video-options > a, .server-list > li, .servers-list > li, [data-server]"):
        txt = li.get_text(" ", strip=True)
        if txt and txt not in seen_labels:
            seen_labels.add(txt)
            server_labels.append(txt)

    iframes = soup.select("iframe")
    for idx, ifr in enumerate(iframes):
        src = ifr.get("data-src") or ifr.get("src") or ""
        if not src or "about:blank" in src or "facebook.com" in src or "google.com" in src:
            continue
        if src.startswith("//"):
            src = "https:" + src
        elif src.startswith("/"):
            parsed = urllib.parse.urlparse(page_url)
            src = f"{parsed.scheme}://{parsed.netloc}{src}"
        if src in seen_urls:
            continue
        seen_urls.add(src)
        label = server_labels[idx] if idx < len(server_labels) else f"Server {len(servers) + 1}"
        if "/dub-player/" in src.lower():
            label = f"{label} (Telugu / Hindi / Tamil)"
        servers.append({
            "server_label": f"Server {len(servers) + 1}",
            "server_name": label,
            "provider": provider_label,
            "id": f"embed::{urllib.parse.quote(src, safe='')}",
            "embed_url": src,
            "quality": "HD",
            "format": "EMBED",
        })
    # Put /dub-player/ (Telugu/Hindi/Tamil audio selector) first so Telugu is ready immediately
    servers.sort(key=lambda s: 0 if "/dub-player/" in s.get("embed_url", "").lower() else 1)
    for idx, s in enumerate(servers):
        s["server_label"] = f"Server {idx + 1}"

    for a_tag in soup.select("a[href]"):
        href = a_tag.get("href") or ""
        low_h = href.lower()
        txt = a_tag.get_text(strip=True) or ""
        if any(ext in low_h for ext in [".mp4", ".m3u8", "streamwish", "filemoon", "vidhide", "dood", "abyss", "zephyrix", "streamtape"]):
            if href.startswith("//"):
                href = "https:" + href
            if href in seen_urls or not href.startswith("http"):
                continue
            seen_urls.add(href)
            is_direct = ".mp4" in low_h or ".m3u8" in low_h
            q_match = re.search(r"(2160p|4k|1080p|720p|480p|360p)", txt + " " + low_h, re.I)
            quality = q_match.group(1).upper() if q_match else "HD"
            servers.append({
                "server_label": f"Server {len(servers) + 1}",
                "server_name": txt[:30] or f"{provider_label} Stream",
                "provider": provider_label,
                "id": f"direct::{urllib.parse.quote(href, safe='')}" if is_direct else f"embed::{urllib.parse.quote(href, safe='')}",
                "embed_url": href,
                "quality": quality,
                "format": "MP4" if ".mp4" in low_h else ("HLS" if ".m3u8" in low_h else "EMBED"),
            })
    return servers


def _parse_episodes_from_html(html_text: str, base_origin: str) -> List[dict]:
    ep_soup = BeautifulSoup(html_text, "html.parser")
    eps = []
    seen_ep_urls = set()
    for a_ep in ep_soup.select("a[href*='/episode/'], .episodes-list a, .episodios a, ul.eplist a"):
        ep_href = a_ep.get("href") or ""
        if not ep_href or "/episode/" not in ep_href.lower():
            continue
        if ep_href.startswith("/"):
            ep_href = base_origin + ep_href
        if ep_href in seen_ep_urls:
            continue
        seen_ep_urls.add(ep_href)
        ep_match = re.search(r"(\d+)x(\d+)", ep_href)
        ep_num = int(ep_match.group(2)) if ep_match else (len(eps) + 1)
        ep_txt = a_ep.get_text(" ", strip=True) or f"Episode {ep_num}"
        eps.append({
            "episode": ep_num,
            "title": ep_txt[:40] or f"Episode {ep_num}",
            "url": ep_href,
        })
    eps.sort(key=lambda x: x["episode"])
    return eps


async def fetch_external_page_details_and_servers(
    http_client: httpx.AsyncClient, raw_id: str, season: int = 0, episode: int = 0
) -> dict:
    """
    Scrape full metadata (synopsis, genres, poster, multi-season episodes via AJAX) AND all embedded stream servers
    (e.g. WatchAnimeWorld Server 1 MultiCloud, Server 2 Abyss, Toonstream, 5MovieRulz, Animerulz, etc.).
    """
    prefix, encoded_url = raw_id.split("_", 1)
    target_url = urllib.parse.unquote(encoded_url)
    provider_label = prefix.upper()
    parsed_target = urllib.parse.urlparse(target_url)
    base_origin = f"{parsed_target.scheme}://{parsed_target.netloc}"

    urls_to_try = [target_url]
    if "watchanimeworld.one" in target_url:
        urls_to_try.append(target_url.replace("watchanimeworld.one", "animeworld-india.me"))

    res = None
    last_status = 0
    for u in urls_to_try:
        try:
            r = await http_client.get(u, headers=BROWSER_HEADERS, timeout=7.0, follow_redirects=True)
            last_status = r.status_code
            if r.status_code == 200:
                res = r
                target_url = u
                parsed_target = urllib.parse.urlparse(target_url)
                base_origin = f"{parsed_target.scheme}://{parsed_target.netloc}"
                break
        except Exception:
            pass

    if res is None:
        slug = parsed_target.path.rstrip("/").rsplit("/", 1)[-1]
        fallback_title = clean_title(slug.replace("-", " ").title() or "Unknown Title")
        is_series_guess = "/series/" in target_url.lower()
        return {
            "id": raw_id,
            "title": fallback_title,
            "raw_title": fallback_title,
            "is_series": is_series_guess,
            "subject_type": 2 if is_series_guess else 1,
            "year": extract_year_from_text(fallback_title, ""),
            "duration": "",
            "genres": ["Anime", "Animation"] if provider_label == "ANIMEWORLD" else ["Cinema"],
            "description": (
                f"{provider_label} ({parsed_target.netloc}) blocked this cloud server IP (HTTP {last_status}). "
                "Please select another server (e.g. MovieBox / HiAnime / Dramachi) above, or run the app locally (`python run.py`) to stream directly from this source."
            ),
            "director": "",
            "stars": "",
            "rating": "8.5",
            "poster_url": "",
            "seasons": [],
            "dubs": [{
                "id": raw_id,
                "subject_id": raw_id,
                "language": "Unavailable on Cloud IP",
                "raw_language": "Unavailable",
                "title": "Unavailable on Cloud IP",
                "is_current": True,
            }],
            "servers": [],
            "active_dub_index": 0,
            "active_language": "Unavailable on Cloud IP",
            "provider": provider_label,
        }

    soup = BeautifulSoup(res.text, "html.parser")

    title_el = soup.select_one("h1.entry-title, h1.title, h1, .film-name, .heading-name")
    raw_title = title_el.get_text(strip=True) if title_el else (soup.title.string if soup.title else "Movie")
    title = clean_title(raw_title)

    desc_el = soup.select_one(".entry-content p, .description, .synopsis, .film-description, .overview, meta[name='description']")
    description = ""
    if desc_el:
        description = desc_el.get("content", "") if desc_el.name == "meta" else desc_el.get_text(strip=True)

    poster_el = soup.select_one("meta[property='og:image'], .poster img, .film-poster img, .entry-content img")
    poster = ""
    if poster_el:
        poster = poster_el.get("content") or poster_el.get("data-src") or poster_el.get("src") or ""

    genres = [g.get_text(strip=True) for g in soup.select(".genres a, .genre a, a[rel='category tag'], .m-genres a, a[rel=tag]") if g.get_text(strip=True)]
    if not genres:
        genres = ["Cinema"]

    # Extract seasons (support WatchAnimeWorld / Torofilm AJAX season selector)
    seasons = []
    season_btns = soup.select("[data-season][data-post]")
    if season_btns:
        seen_s = set()
        season_tasks = []
        season_nums = []
        for btn in season_btns:
            s_val = btn.get("data-season")
            p_val = btn.get("data-post")
            if s_val and p_val and s_val.isdigit() and s_val not in seen_s:
                seen_s.add(s_val)
                season_nums.append(int(s_val))
                season_tasks.append(
                    http_client.post(
                        f"{base_origin}/wp-admin/admin-ajax.php",
                        data={"action": "action_select_season", "season": s_val, "post": p_val},
                        headers=BROWSER_HEADERS,
                        timeout=5.0,
                    )
                )
        ajax_resps = await asyncio.gather(*season_tasks, return_exceptions=True)
        for s_num, ajax_r in zip(season_nums, ajax_resps):
            if hasattr(ajax_r, "status_code") and ajax_r.status_code == 200:
                eps = _parse_episodes_from_html(ajax_r.text, base_origin)
                if eps:
                    seasons.append({"season": s_num, "episodes": eps})
        seasons.sort(key=lambda s: s["season"])

    if not seasons:
        fallback_eps = _parse_episodes_from_html(res.text, base_origin)
        if fallback_eps:
            seasons.append({"season": 1, "episodes": fallback_eps[:100]})

    is_series = bool(seasons) or "/series/" in target_url.lower()

    # Extract servers from current page, OR from target episode page if series
    servers = _extract_servers_from_soup(soup, target_url, provider_label)
    if is_series and seasons:
        ep_url_to_fetch = None
        if season > 0 and episode > 0:
            s_obj = next((s for s in seasons if s["season"] == season), seasons[0])
            ep_obj = next((e for e in s_obj["episodes"] if e["episode"] == episode), s_obj["episodes"][0] if s_obj["episodes"] else None)
            if ep_obj:
                ep_url_to_fetch = ep_obj["url"]
        elif not servers and seasons[0]["episodes"]:
            ep_url_to_fetch = seasons[0]["episodes"][0]["url"]

        if ep_url_to_fetch:
            try:
                ep_r = await http_client.get(ep_url_to_fetch, headers=BROWSER_HEADERS, timeout=6.0, follow_redirects=True)
                if ep_r.status_code == 200:
                    ep_soup = BeautifulSoup(ep_r.text, "html.parser")
                    ep_servers = _extract_servers_from_soup(ep_soup, ep_url_to_fetch, provider_label)
                    if ep_servers:
                        servers = ep_servers
            except Exception as e:
                logger.debug(f"Episode server fetch error for {ep_url_to_fetch}: {e}")

    lang_labels = " ".join(s.get("server_name", "") for s in servers)
    lang_tag = detect_language_tag(raw_title + " " + lang_labels) or ("Telugu / Hindi / Tamil" if provider_label == "ANIMEWORLD" else "Multi Audio")
    if provider_label == "ANIMEWORLD":
        dubs_list = [
            {"id": raw_id, "subject_id": raw_id, "language": "Telugu", "raw_language": "Telugu", "title": "Telugu", "is_current": True},
            {"id": raw_id, "subject_id": raw_id, "language": "Hindi", "raw_language": "Hindi", "title": "Hindi", "is_current": False},
            {"id": raw_id, "subject_id": raw_id, "language": "Tamil", "raw_language": "Tamil", "title": "Tamil", "is_current": False},
            {"id": raw_id, "subject_id": raw_id, "language": "English", "raw_language": "English", "title": "English", "is_current": False},
        ]
    else:
        dubs_list = [{
            "id": raw_id,
            "subject_id": raw_id,
            "language": lang_tag,
            "raw_language": lang_tag,
            "title": lang_tag,
            "is_current": True,
        }]
    return {
        "id": raw_id,
        "title": title,
        "raw_title": raw_title,
        "is_series": is_series,
        "subject_type": 2 if is_series else 1,
        "year": extract_year_from_text(raw_title, ""),
        "duration": "",
        "genres": genres[:6],
        "description": description or f"Stream {title} via {provider_label}.",
        "director": "",
        "stars": "",
        "rating": "8.5",
        "poster_url": poster,
        "seasons": seasons,
        "dubs": dubs_list,
        "servers": servers,
        "active_dub_index": 0,
        "active_language": lang_tag,
        "provider": provider_label,
    }


# ----------------- Aggregated Multi-Search Engine -----------------
class SearchAggregator:
    def __init__(self, moviebox_client: MovieBoxClient):
        self.moviebox = moviebox_client

    async def multi_search(self, http_client: httpx.AsyncClient, query: str, provider: str = "all") -> List[dict]:
        """
        Search concurrently across ALL sources (MovieBox, Dramachi, 4KHDHub, 5MovieRulz,
        AnimeWorld, Toonstream, HiAnime/Aniwatch, Animerulz, AnimeKai, DeadToons, Animelok, AnimeCat, AnimeFrenzy).
        Deduplicates same-name titles into a single card with a merged `servers` list!
        """
        dramachi = DramachiProvider(http_client)

        web_scrapers = [
            GenericWebScraper(http_client, "4khd", "4KHDHub", ["https://4khdhub.one", "https://4khdhub.dad"], default_genres=["4K Ultra HD", "Cinema"]),
            GenericWebScraper(http_client, "movierulz", "5MovieRulz", ["https://www.5movierulz.dentist", "https://5movierulz.vet", "https://5movierulz.tc"], default_genres=["Telugu", "Hindi", "Cinema"]),
            GenericWebScraper(http_client, "animeworld", "AnimeWorld", ["https://watchanimeworld.one", "https://animeworld-india.me"], default_genres=["Anime", "Action"], is_anime=True),
            GenericWebScraper(http_client, "toonstream", "Toonstream", ["https://toonstream.love", "https://toonstream.co"], default_genres=["Anime", "Cartoon"], is_anime=True),
            GenericWebScraper(http_client, "hianime", "HiAnime", ["https://hianime.biz.pl", "https://hianime.to"], search_path="search?keyword={q}", default_genres=["Anime", "Animation"], is_anime=True),
            GenericWebScraper(http_client, "animerulz", "Animerulz", ["https://animerulz.com.in", "https://animerulz.net"], default_genres=["Anime", "Sub/Dub"], is_anime=True),
            GenericWebScraper(http_client, "animekai", "AnimeKai", ["https://animekai.to", "https://animekai.bz"], search_path="browser?keyword={q}", default_genres=["Anime"], is_anime=True),
            GenericWebScraper(http_client, "deadtoons", "DeadToons", ["https://deadtoons.co", "https://deadtoons.org"], default_genres=["Anime", "Hindi Dub"], is_anime=True),
            GenericWebScraper(http_client, "animelok", "Animelok", ["https://animelok.com", "https://animecat.net", "https://animefrenzy.cc"], default_genres=["Anime"], is_anime=True),
        ]

        async def run_with_timeout(coro, timeout=4.2):
            try:
                return await asyncio.wait_for(coro, timeout=timeout)
            except Exception:
                return []

        tasks = []

        # 1. MovieBox primary search
        if provider in ["all", "moviebox"]:
            async def run_mb():
                loop = asyncio.get_event_loop()
                items = await loop.run_in_executor(None, self.moviebox.search, query)
                for it in items:
                    it["provider"] = "MovieBox"
                return items
            tasks.append(run_with_timeout(run_mb(), timeout=5.5))

        # 2. Dramachi search
        if provider in ["all", "dramachi"]:
            tasks.append(run_with_timeout(dramachi.search(query), timeout=4.2))

        # 3. All external web scrapers in parallel
        for scraper in web_scrapers:
            if provider == "all" or provider == scraper.prefix or (provider == "anime" and scraper.is_anime):
                tasks.append(run_with_timeout(scraper.search(query), timeout=4.2))

        # 4. Also search full WatchAnimeWorld sitemap index so zero titles are ever missed
        if provider in ["all", "anime", "animeworld"]:
            async def search_aw_index():
                idx_items = await get_animeworld_full_index(http_client)
                q_low = query.strip().lower()
                q_tokens = [t for t in re.split(r"\s+", q_low) if len(t) > 1]
                matched = []
                for it in idx_items:
                    t_low = (it.get("title") or "").lower()
                    if q_low in t_low or (q_tokens and all(tok in t_low for tok in q_tokens)):
                        matched.append(it)
                return matched[:20]
            tasks.append(run_with_timeout(search_aw_index(), timeout=4.2))

        results_lists = await asyncio.gather(*tasks, return_exceptions=True)

        flat_items = []
        for res in results_lists:
            if isinstance(res, list):
                flat_items.extend(res)

        combined = merge_and_deduplicate_items(flat_items)

        q_low = query.strip().lower()
        q_norm = normalize_merge_key(query)
        word_re = re.compile(r"\b" + re.escape(q_low) + r"\b") if q_low else None

        def relevance_key(item: dict):
            t_low = (item.get("title") or "").lower()
            t_norm = normalize_merge_key(item.get("title") or "")
            if t_norm == q_norm or t_low == q_low:
                rank = 0
            elif t_low.startswith(q_low):
                rank = 1
            elif word_re and word_re.search(t_low):
                rank = 2
            else:
                rank = 3
            # Within same relevance tier, prefer items with posters and primary MovieBox/AnimeWorld
            has_poster = 0 if item.get("poster_url") else 1
            prov_rank = 0 if item.get("provider") in ("MovieBox", "AnimeWorld") else 1
            return (rank, has_poster, prov_rank)

        combined.sort(key=relevance_key)
        return combined
