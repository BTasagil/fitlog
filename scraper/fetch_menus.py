import calendar
import datetime
import json
import re
from pathlib import Path

import requests
from bs4 import BeautifulSoup

HEADERS = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"
}

TR_MONTHS = {
    "ocak": 1, "şubat": 2, "mart": 3, "nisan": 4,
    "mayıs": 5, "haziran": 6, "temmuz": 7, "ağustos": 8,
    "eylül": 9, "ekim": 10, "kasım": 11, "aralık": 12,
}


def parse_tr_date(text: str) -> str | None:
    m = re.search(r"(\d{1,2})\s+([A-Za-zÇĞİÖŞÜçğıöşü]+)\s+(\d{4})", text)
    if not m:
        return None
    day = int(m.group(1))
    month_name = m.group(2).replace("İ", "i").replace("I", "ı").lower()
    year = int(m.group(3))
    month = TR_MONTHS.get(month_name)
    if not month:
        return None
    return f"{year:04d}-{month:02d}-{day:02d}"


def parse_kyk_option(text: str) -> dict:
    parts = [p.strip() for p in text.split("+") if p.strip()]
    if len(parts) > 1:
        return {"type": "combo", "parts": parts}
    return {"type": "single", "name": parts[0], "kcal": None, "portion": None}


def parse_kyk_line(raw: str) -> dict | None:
    raw = re.sub(r"\s+", " ", raw).strip()
    if not raw or "kcal" in raw.lower():
        return None

    if "/" in raw:
        opts_raw = [o.strip() for o in raw.split("/") if o.strip()]
        # "Peynirli/Ispanaklı Börek" veya "Siyah/Yeşil Zeytin" gibi ortak isimleri dağıt
        if len(opts_raw) >= 2 and "+" not in raw:
            last_words = opts_raw[-1].split()
            if len(last_words) >= 2 and all(len(o.split()) == 1 for o in opts_raw[:-1]):
                shared_noun = " ".join(last_words[1:])
                opts_raw = [f"{o} {shared_noun}" for o in opts_raw[:-1]] + [opts_raw[-1]]

        options = [parse_kyk_option(o) for o in opts_raw]
        return {"type": "choice", "options": options, "raw": raw}

    if "+" in raw:
        parts = [p.strip() for p in raw.split("+") if p.strip()]
        return {"type": "combo", "parts": parts, "raw": raw}

    return {"type": "single", "name": raw, "kcal": None, "portion": None}


def fetch_kyk_izmir_dinner(month_shift: int = 0) -> list[dict]:
    sess = requests.Session()
    home = sess.get("https://kykyemek.com/", headers=HEADERS, timeout=20)
    home.raise_for_status()

    url = "https://kykyemek.com/Menu/GetDailyMenu/İzmir"
    params = {"city": "İzmir", "mealType": "true", "monthShift": month_shift}
    headers = {
        **HEADERS,
        "X-Requested-With": "XMLHttpRequest",
        "Referer": "https://kykyemek.com/",
        "Accept": "application/json, text/javascript, */*; q=0.01",
    }

    r = sess.get(url, params=params, headers=headers, timeout=20)
    r.raise_for_status()
    html = r.json().get("html", "")
    soup = BeautifulSoup(html, "html.parser")

    days = []
    for card in soup.select("div.card"):
        date_el = card.select_one("p.cardDate")
        if not date_el:
            continue
        date_str = parse_tr_date(date_el.get_text(" ", strip=True))
        if not date_str:
            continue

        body = card.select_one("div.card-body")
        if not body:
            continue
        first_div = body.find("div", recursive=False)
        if not first_div:
            continue

        items = []
        for p in first_div.find_all("p", recursive=False):
            parsed = parse_kyk_line(p.get_text(" ", strip=True))
            if parsed:
                items.append(parsed)

        if items:
            days.append({
                "date": date_str,
                "source": "kyk_izmir_dinner",
                "items": items,
            })

    return days
def clean_iyte_name(raw: str) -> str:
    cleaned = re.split(r"Alerjen uyarısı:", raw, flags=re.IGNORECASE)[0]
    return " ".join(cleaned.split()).strip()


def fetch_iyte_month(year: int, month: int) -> list[dict]:
    url = "https://yks.iyte.edu.tr/LoginYemekMenu.aspx"
    sess = requests.Session()
    r = sess.get(url, headers=HEADERS, timeout=20)
    r.raise_for_status()
    soup = BeautifulSoup(r.text, "html.parser")

    num_days = calendar.monthrange(year, month)[1]
    days = []

    for day in range(1, num_days + 1):
        date_obj = datetime.date(year, month, day)
        if date_obj.weekday() >= 5:
            continue

        date_str = date_obj.isoformat()
        data = {
            i["name"]: i.get("value", "")
            for i in soup.find_all("input", {"name": True})
        }
        data["__EVENTTARGET"] = "selectedMenuDate"
        data["selectedMenuDate"] = date_str

        resp = sess.post(url, data=data, headers=HEADERS, timeout=20)
        resp.raise_for_status()
        soup = BeautifulSoup(resp.text, "html.parser")

        tables = soup.find_all("table")
        if not tables:
            continue

        items = []
        for tr in tables[0].find_all("tr"):
            tds = tr.find_all("td")
            if len(tds) < 2:
                continue
            name = clean_iyte_name(tds[0].get_text(" ", strip=True))
            kcal_txt = tds[1].get_text(strip=True)
            if not name or name.upper() == "AD":
                continue
            kcal_match = re.search(r"\d+", kcal_txt)
            kcal = int(kcal_match.group()) if kcal_match else None
            items.append({
                "type": "single",
                "name": name,
                "kcal": kcal,
                "portion": None,
            })

        if items:
            days.append({
                "date": date_str,
                "source": "iyte_lunch",
                "items": items,
            })

    return days


def main():
    today = datetime.date.today()
    print(f"Menüler çekiliyor: {today.year}-{today.month:02d} ...")

    kyk_days = fetch_kyk_izmir_dinner(month_shift=0)
    print(f"KYK İzmir Akşam: {len(kyk_days)} gün bulundu.")

    iyte_days = fetch_iyte_month(today.year, today.month)
    print(f"İYTE Günlük Menü: {len(iyte_days)} gün bulundu.")

    payload = {
        "generated_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "month": f"{today.year}-{today.month:02d}",
        "days": kyk_days + iyte_days,
    }

    out_dir = Path("scraper/output")
    out_dir.mkdir(parents=True, exist_ok=True)
    out_file = out_dir / "latest.json"
    out_file.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(f"Kaydedildi: {out_file}")

    if kyk_days:
        print("\n--- Örnek KYK Günü ---")
        print(json.dumps(kyk_days[0], ensure_ascii=False, indent=2))
    if iyte_days:
        print("\n--- Örnek İYTE Günü ---")
        print(json.dumps(iyte_days[0], ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()