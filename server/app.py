"""Serveur de conversion Sonoria : lien YouTube / Spotify -> MP3.

Lancement : uvicorn app:app --host 0.0.0.0 --port 8000
Variables : SONORIA_API_KEY (cle secrete demandee a l'appli), SONORIA_DATA (dossier de travail)
"""
import html
import os
import re
import shutil
import threading
import time
import urllib.request
import uuid
from pathlib import Path
from urllib.parse import urlparse

import yt_dlp
from fastapi import FastAPI, Header, HTTPException
from fastapi.responses import FileResponse
from pydantic import BaseModel

API_KEY = os.environ.get("SONORIA_API_KEY", "")
DATA = Path(os.environ.get("SONORIA_DATA", "./data"))
DATA.mkdir(parents=True, exist_ok=True)

app = FastAPI(title="Sonoria converter")
jobs: dict[str, dict] = {}
slots = threading.Semaphore(2)  # 2 conversions en meme temps au maximum

NOISE = re.compile(
    r"\s*[\(\[][^\)\]]*(official|lyrics?|audio|video|clip|mv|m/v|hd|4k|remaster)[^\)\]]*[\)\]]",
    re.IGNORECASE,
)


class ConvertRequest(BaseModel):
    url: str


def check_key(key: str | None):
    if API_KEY and key != API_KEY:
        raise HTTPException(status_code=401, detail="Cle du serveur incorrecte.")


def clean(s: str) -> str:
    return NOISE.sub("", s or "").strip()


def spotify_lookup(url: str) -> tuple[str, str]:
    """Retrouve titre + chanteur d'un lien Spotify (titre uniquement, pas playlist/album)."""
    path = urlparse(url).path
    if "/track/" not in path:
        raise ValueError("Colle le lien d'un titre Spotify (pas d'une playlist ou d'un album).")
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=15) as r:
        page = r.read().decode("utf-8", "ignore")

    def meta(prop: str) -> str:
        m = re.search(rf'<meta[^>]+property="{prop}"[^>]+content="([^"]*)"', page)
        return html.unescape(m.group(1)) if m else ""

    title = meta("og:title")
    desc = meta("og:description")  # "Chanteur · Album · Titre · 2021" (selon les pages)
    artist = desc.split("·")[0].strip() if desc else ""
    if not title:
        raise ValueError("Impossible de lire ce lien Spotify.")
    return title, artist


def run(job_id: str, url: str):
    job = jobs[job_id]
    with slots:
        job["status"] = "running"
        out = DATA / job_id
        out.mkdir(parents=True, exist_ok=True)
        try:
            target = url
            sp_artist = ""
            sp_title = ""
            if "spotify.com" in url:
                sp_title, sp_artist = spotify_lookup(url)
                target = f"ytsearch1:{sp_artist} {sp_title} audio"

            def hook(d):
                if d.get("status") == "downloading":
                    total = d.get("total_bytes") or d.get("total_bytes_estimate") or 0
                    if total:
                        job["progress"] = min(90, 90 * d.get("downloaded_bytes", 0) / total)
                elif d.get("status") == "finished":
                    job["progress"] = 92

            opts = {
                "format": "bestaudio/best",
                "outtmpl": str(out / "%(id)s.%(ext)s"),
                "noplaylist": True,
                "writethumbnail": True,
                "quiet": True,
                "no_warnings": True,
                "progress_hooks": [hook],
                "match_filter": yt_dlp.utils.match_filter_func("duration < 1200 & !is_live"),
                "postprocessors": [
                    {"key": "FFmpegExtractAudio", "preferredcodec": "mp3", "preferredquality": "320"},
                    {"key": "FFmpegThumbnailsConvertor", "format": "jpg", "when": "before_dl"},
                    {"key": "FFmpegMetadata", "add_metadata": True},
                    {"key": "EmbedThumbnail"},
                ],
            }
            with yt_dlp.YoutubeDL(opts) as ydl:
                info = ydl.extract_info(target, download=True)
            if info and "entries" in info:
                entries = [e for e in info["entries"] if e]
                info = entries[0] if entries else None
            files = list(out.glob("*.mp3"))
            if not info or not files:
                raise ValueError("Aucun fichier produit (video trop longue ou indisponible ?).")

            raw_title = clean(info.get("track") or info.get("title") or "Sans titre")
            artist = info.get("artist") or ""
            if not artist and " - " in raw_title:
                artist, raw_title = [p.strip() for p in raw_title.split(" - ", 1)]
            if not artist:
                artist = (info.get("uploader") or "").replace(" - Topic", "").strip()
            title = sp_title or raw_title
            artist = sp_artist or artist

            mp3 = files[0]
            try:  # ecrit titre + chanteur dans les tags du MP3
                import mutagen
                from mutagen.easyid3 import EasyID3

                audio = mutagen.File(str(mp3), easy=True)
                if audio is None:
                    audio = EasyID3()
                if audio.tags is None:
                    audio.add_tags()
                audio["title"] = title
                if artist:
                    audio["artist"] = artist
                audio.save(str(mp3))
            except Exception:
                pass

            job.update(status="done", progress=100, title=title, artist=artist, file=str(mp3))
        except Exception as e:  # noqa: BLE001
            job.update(status="error", error=str(e).replace("ERROR: ", "")[:300])
            shutil.rmtree(out, ignore_errors=True)


def cleanup():
    """Supprime les anciennes conversions (plus d'une heure)."""
    now = time.time()
    for jid in list(jobs):
        if now - jobs[jid]["created"] > 3600:
            shutil.rmtree(DATA / jid, ignore_errors=True)
            jobs.pop(jid, None)


@app.post("/convert")
def convert(req: ConvertRequest, x_api_key: str | None = Header(default=None)):
    check_key(x_api_key)
    url = req.url.strip()
    host = (urlparse(url).hostname or "").lower()
    allowed = ("youtube.com", "youtu.be", "music.youtube.com", "spotify.com")
    if not any(host == h or host.endswith("." + h) for h in allowed):
        raise HTTPException(status_code=400, detail="Seuls les liens YouTube et Spotify sont acceptes.")
    cleanup()
    jid = uuid.uuid4().hex
    jobs[jid] = {"status": "queued", "progress": 0, "created": time.time()}
    threading.Thread(target=run, args=(jid, url), daemon=True).start()
    return {"id": jid}


@app.get("/jobs/{jid}")
def job(jid: str, x_api_key: str | None = Header(default=None)):
    check_key(x_api_key)
    j = jobs.get(jid)
    if not j:
        raise HTTPException(status_code=404, detail="Conversion introuvable.")
    return {k: v for k, v in j.items() if k not in ("file", "created")}


@app.get("/files/{jid}")
def files(jid: str, x_api_key: str | None = Header(default=None)):
    check_key(x_api_key)
    j = jobs.get(jid)
    if not j or j.get("status") != "done":
        raise HTTPException(status_code=404, detail="Fichier indisponible.")
    return FileResponse(j["file"], media_type="audio/mpeg", filename=Path(j["file"]).name)


@app.get("/health")
def health():
    return {"ok": True}
