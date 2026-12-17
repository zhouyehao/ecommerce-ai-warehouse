"""下载 Olist 巴西电商公开数据集（8 张核心表，约 63MB）。

数据来源：Kaggle "Brazilian E-Commerce Public Dataset by Olist"（CC BY-NC-SA 4.0），
本脚本从公开 GitHub 镜像拉取，并校验文件大小与 MD5，避免脏文件进入 ODS。

用法:
    python -m ingestion.download_olist [--force]
环境变量:
    OLIST_RAW_DIR       本地存放目录（默认 <repo>/data/raw）
    OLIST_MIRROR_BASE   镜像基地址（默认 mara/mara-olist-ecommerce-data）
"""
from __future__ import annotations

import argparse
import hashlib
import os
import sys
import time
import urllib.request
from pathlib import Path

DEFAULT_BASE = "https://raw.githubusercontent.com/mara/mara-olist-ecommerce-data/master/data/olist-ecommerce"

# 文件名 -> (字节数, md5)。数据为静态快照，校验不通过直接报错。
FILES: dict[str, tuple[int, str]] = {
    "olist_orders_dataset.csv": (17654914, "8bd60e55c1ca229d9f70b62f3e72f22c"),
    "olist_order_items_dataset.csv": (15438671, "f4fa76976662e9cba0633f9e49ed2645"),
    "olist_order_payments_dataset.csv": (5777138, "75ce0c041d18e5f250c5cea9a8042944"),
    "olist_order_reviews_dataset.csv": (14409007, "7d582531e5ed47538bc4b166c61f911d"),
    "olist_customers_dataset.csv": (9033957, "8a2c4244856aab4bde3b8ed81f8ca251"),
    "olist_products_dataset.csv": (2379446, "e935401104a3669223b83c9a01fdf5ca"),
    "olist_sellers_dataset.csv": (174703, "5b22c02facdf842d6c0aea36e1849018"),
    "product_category_name_translation.csv": (2613, "4196d142e8f2b9697521fc50c97f626b"),
}


def repo_root() -> Path:
    return Path(__file__).resolve().parents[1]


def raw_dir() -> Path:
    return Path(os.getenv("OLIST_RAW_DIR", repo_root() / "data" / "raw"))


def md5sum(path: Path) -> str:
    h = hashlib.md5()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def verify(path: Path, size: int, md5: str) -> bool:
    return path.exists() and path.stat().st_size == size and md5sum(path) == md5


def download_all(force: bool = False) -> Path:
    target_dir = raw_dir()
    target_dir.mkdir(parents=True, exist_ok=True)
    base = os.getenv("OLIST_MIRROR_BASE", DEFAULT_BASE).rstrip("/")

    for name, (size, md5) in FILES.items():
        dest = target_dir / name
        if not force and verify(dest, size, md5):
            print(f"[skip] {name} 已存在且校验通过")
            continue
        url = f"{base}/{name}"
        last_err: Exception | None = None
        for attempt in range(1, 4):
            try:
                print(f"[get ] {name} (尝试 {attempt}/3)")
                tmp = dest.with_suffix(dest.suffix + ".part")
                with urllib.request.urlopen(url, timeout=120) as resp, tmp.open("wb") as out:
                    while True:
                        chunk = resp.read(1 << 20)
                        if not chunk:
                            break
                        out.write(chunk)
                if not verify(tmp, size, md5):
                    raise ValueError(f"校验失败: size={tmp.stat().st_size}/{size}, md5={md5sum(tmp)}/{md5}")
                tmp.replace(dest)
                last_err = None
                break
            except Exception as exc:  # 网络抖动重试
                last_err = exc
                print(f"[warn] {name} 第 {attempt} 次失败: {exc}", file=sys.stderr)
                time.sleep(2 * attempt)
        if last_err is not None:
            raise RuntimeError(f"下载 {name} 失败: {last_err}") from last_err

    print(f"[ok  ] 原始数据就绪: {target_dir}")
    return target_dir


def main() -> None:
    parser = argparse.ArgumentParser(description="下载并校验 Olist 原始数据")
    parser.add_argument("--force", action="store_true", help="忽略本地缓存，强制重新下载")
    args = parser.parse_args()
    download_all(force=args.force)


if __name__ == "__main__":
    main()
