#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""آپلود ویدیوهای معرفی پارسا اپس در کانال رسمی یوتیوب با YouTube Data API v3.

این اسکریپت فقط روی رایانهٔ خودتان و با حساب گوگل خودتان اجرا می‌شود؛
رمز عبور یا توکن هرگز داخل کد یا Git قرار نمی‌گیرد.

آماده‌سازی (یک بار):
  1) در https://console.cloud.google.com یک پروژه بسازید و
     «YouTube Data API v3» را فعال کنید.
  2) در بخش Credentials یک OAuth client از نوع Desktop بسازید و فایل
     دانلودشده را با نام client_secret.json کنار همین اسکریپت بگذارید.
  3) نصب وابستگی‌ها:  pip install -r tools/youtube/requirements.txt

اجرا:
  # بررسی بدون آپلود (بدون نیاز به حساب گوگل):
  python3 tools/youtube/upload_to_youtube.py --dry-run

  # آپلود خصوصی (پیش‌فرض)؛ بعد از بازبینی در YouTube Studio منتشر کنید:
  python3 tools/youtube/upload_to_youtube.py

  # آپلود مستقیم عمومی:
  python3 tools/youtube/upload_to_youtube.py --privacy public

همهٔ ویدیوها در پلی‌لیست «معرفی اپلیکیشن‌های پارسا اپس» قرار می‌گیرند و
تامبنیل آمادهٔ کنار هر ویدیو روی آن تنظیم می‌شود. شناسه و نشانی هر
ویدیوی آپلودشده در docs/youtube/upload-results.json ذخیره می‌شود.
"""
import argparse
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
VIDEOS_DIR = os.path.join(ROOT, "docs", "youtube", "videos")
METADATA_PATH = os.path.join(HERE, "videos_metadata.json")
CLIENT_SECRET = os.path.join(HERE, "client_secret.json")
TOKEN_PATH = os.path.join(HERE, "token.json")
RESULTS_PATH = os.path.join(ROOT, "docs", "youtube", "upload-results.json")
SCOPES = [
    "https://www.googleapis.com/auth/youtube.upload",
    "https://www.googleapis.com/auth/youtube",
]


def load_metadata(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def validate(meta, videos_dir):
    errors = []
    for video in meta.get("videos", []):
        vid_id = video.get("id", "?")
        for field in ("file", "thumbnail", "title", "description", "tags"):
            if not video.get(field):
                errors.append(f"{vid_id}: فیلد {field} خالی است")
        if len(video.get("title", "")) > 100:
            errors.append(f"{vid_id}: عنوان بیشتر از ۱۰۰ کاراکتر است")
        if len(video.get("description", "")) > 5000:
            errors.append(f"{vid_id}: توضیحات بیشتر از ۵۰۰۰ کاراکتر است")
        for name in (video.get("file"), video.get("thumbnail")):
            if name and not os.path.isfile(os.path.join(videos_dir, name)):
                errors.append(f"{vid_id}: فایل پیدا نشد: {name}")
    return errors


def get_service():
    from google.auth.transport.requests import Request
    from google.oauth2.credentials import Credentials
    from google_auth_oauthlib.flow import InstalledAppFlow
    from googleapiclient.discovery import build

    if not os.path.isfile(CLIENT_SECRET):
        sys.exit(
            f"فایل client_secret.json پیدا نشد: {CLIENT_SECRET}\n"
            "راهنمای ساخت آن در docs/youtube/PUBLISH_FA.md آمده است."
        )
    creds = None
    if os.path.isfile(TOKEN_PATH):
        creds = Credentials.from_authorized_user_file(TOKEN_PATH, SCOPES)
    if not creds or not creds.valid:
        if creds and creds.expired and creds.refresh_token:
            creds.refresh(Request())
        else:
            flow = InstalledAppFlow.from_client_secrets_file(CLIENT_SECRET, SCOPES)
            creds = flow.run_local_server(port=0)
    with open(TOKEN_PATH, "w", encoding="utf-8") as f:
        f.write(creds.to_json())
    return build("youtube", "v3", credentials=creds)


def find_or_create_playlist(youtube, title):
    request = youtube.playlists().list(part="snippet", mine=True, maxResults=50)
    while request is not None:
        response = request.execute()
        for item in response.get("items", []):
            if item["snippet"]["title"] == title:
                return item["id"]
        request = youtube.playlists().list_next(request, response)
    created = youtube.playlists().insert(
        body={
            "snippet": {"title": title, "description": "ویدیوهای معرفی رسمی اپلیکیشن‌های استودیو پارسا اپس"},
            "status": {"privacyStatus": "private"},
        },
        part="snippet,status",
    ).execute()
    print(f"پلی‌لیست ساخته شد: {title} ({created['id']})")
    return created["id"]


def upload_one(youtube, playlist_id, video, videos_dir, privacy):
    from googleapiclient.http import MediaFileUpload

    body = {
        "snippet": {
            "title": video["title"],
            "description": video["description"],
            "tags": video["tags"],
            "categoryId": video.get("categoryId", "27"),
            "defaultLanguage": video.get("language", "fa"),
            "defaultAudioLanguage": video.get("language", "fa"),
        },
        "status": {
            "privacyStatus": privacy,
            "selfDeclaredMadeForKids": bool(video.get("madeForKids", False)),
        },
    }
    media = MediaFileUpload(
        os.path.join(videos_dir, video["file"]),
        chunksize=8 * 1024 * 1024,
        resumable=True,
    )
    request = youtube.videos().insert(
        part="snippet,status", body=body, media_body=media
    )
    response = None
    while response is None:
        status, response = request.next_chunk()
        if status:
            print(f"  آپلود {video['id']}: {int(status.progress() * 100)}٪", flush=True)
    video_id = response["id"]
    youtube.thumbnails().set(
        videoId=video_id,
        media_body=os.path.join(videos_dir, video["thumbnail"]),
    ).execute()
    youtube.playlistItems().insert(
        part="snippet",
        body={
            "snippet": {
                "playlistId": playlist_id,
                "resourceId": {"kind": "youtube#video", "videoId": video_id},
            }
        },
    ).execute()
    url = f"https://www.youtube.com/watch?v={video_id}"
    print(f"  تمام شد: {url}")
    return {"id": video_id, "url": url, "privacy": privacy}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true",
                        help="فقط اعتبارسنجی فایل‌ها و متادیتا، بدون آپلود")
    parser.add_argument("--privacy", choices=["private", "unlisted", "public"],
                        default="private",
                        help="مخفی (پیش‌فرض) / فقط با لینک / عمومی")
    parser.add_argument("--only", nargs="*",
                        help="فقط ویدیوهای با این شناسه‌ها آپلود شوند")
    args = parser.parse_args()

    meta = load_metadata(METADATA_PATH)
    errors = validate(meta, VIDEOS_DIR)
    if errors:
        for error in errors:
            print(f"خطا: {error}")
        sys.exit(1)
    print(f"اعتبارسنجی {len(meta['videos'])} ویدیو موفق بود.")
    if args.dry_run:
        print("dry-run تمام شد؛ چیزی آپلود نشد.")
        return

    videos = meta["videos"]
    if args.only:
        videos = [v for v in videos if v["id"] in args.only]

    youtube = get_service()
    playlist_id = find_or_create_playlist(
        youtube, meta["channel"]["playlist_title"]
    )
    results = {}
    if os.path.isfile(RESULTS_PATH):
        with open(RESULTS_PATH, encoding="utf-8") as f:
            results = json.load(f)
    for video in videos:
        print(f"=== {video['id']} ===")
        results[video["id"]] = upload_one(
            youtube, playlist_id, video, VIDEOS_DIR, args.privacy
        )
        with open(RESULTS_PATH, "w", encoding="utf-8") as f:
            json.dump(results, f, ensure_ascii=False, indent=2)
    print(f"نتایج در {RESULTS_PATH} ذخیره شد.")


if __name__ == "__main__":
    main()
