# Serveur de conversion Sonoria

Petit serveur qui transforme un lien YouTube (ou un titre Spotify, retrouvé sur YouTube) en MP3 avec pochette et tags.

## Lancer avec Docker (le plus simple)

```bash
cd server
docker build -t sonoria-server .
docker run -d --restart unless-stopped -p 8000:8000 \
  -e SONORIA_API_KEY=choisis-une-cle-secrete \
  -v sonoria-data:/data sonoria-server
```

## Lancer sans Docker

Il faut Python 3.10+ et `ffmpeg` installé.

```bash
cd server
pip install -r requirements.txt
SONORIA_API_KEY=choisis-une-cle-secrete uvicorn app:app --host 0.0.0.0 --port 8000
```

## Dans l'appli

Profil > Serveur de conversion :
- Adresse : `http://IP-DE-TON-PC:8000` (ou ton adresse https si le serveur est en ligne)
- Clé secrète : la même que `SONORIA_API_KEY`

## Conseils

- Héberge-le chez toi (un PC allumé) plutôt que sur un serveur en ligne : YouTube bloque souvent les adresses de datacenters. Pour l'utiliser hors de chez toi, passe par un VPN privé comme Tailscale.
- Si YouTube change et que les conversions échouent : `pip install -U yt-dlp` (ou reconstruis l'image Docker).
- Seuls les liens YouTube et Spotify de titres sont acceptés, durée maximale 20 minutes.
