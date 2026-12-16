"""Verify that installed-app evidence is distinct before updating the gallery."""
import hashlib


APP_LEVELS = {'Android app', 'iPhone simulator', 'iPad simulator'}


def check_primary_images(records, repo, staged=None):
    staged = staged or {}
    seen = {}
    for row in records:
        for platform in ('Android', 'iOS'):
            if row[platform + ' evidence'] not in APP_LEVELS:
                continue
            path = repo / row[platform + ' image']
            digest = hashlib.sha256(staged.get(path, path).read_bytes()).digest()
            key = platform, digest
            if key in seen:
                raise ValueError(f"{platform} repeats a primary image for {seen[key]} and {row['Scene']}")
            seen[key] = row['Scene']
