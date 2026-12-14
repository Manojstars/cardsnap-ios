#!/usr/bin/env python3
"""Mirror of CardParser.swift rules (same regexes/heuristics) to verify parsing logic
on this Linux VM where no Swift toolchain exists. The authoritative test is
CardSnapTests/CardParserTests.swift run by macOS CI."""
import re

EMAIL = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
WEB = re.compile(r"(?:https?://)?(?:www\.)[A-Za-z0-9.-]+\.[A-Za-z]{2,}(?:/[^\s]*)?")
GSTIN = re.compile(r"\b[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]\b")
PHONE_CAND = re.compile(r"\+?\d[\d\s\-().]{6,}\d")
PIN = re.compile(r"\b[1-9][0-9]{5}\b")

TITLE_KW = ["manager","director","founder","co-founder","ceo","cto","cfo","coo","engineer",
 "consultant","head","vp","vice president","sales","marketing","partner","proprietor","owner",
 "architect","designer","developer","analyst","executive","officer","president","chairman",
 "principal","lead","specialist","representative","doctor","dr."]
COMPANY_MARKERS = ["pvt","ltd","llc","inc","gmbh","technologies","technology","solutions","labs",
 "studio","systems","consulting","enterprises","industries","services","software","digital","group","company","&"]
FREE_MAIL = {"gmail.com","yahoo.com","yahoo.in","hotmail.com","outlook.com","icloud.com","rediffmail.com"}
ADDR_KW = ["road","street","nagar","layout","floor","block","sector","phase","bengaluru","bangalore",
 "mumbai","delhi","chennai","hyderabad","pune","kolkata","ahmedabad","india","ave","blvd","suite","plot"]

def normalize_phone(raw):
    raw = raw.strip()
    digits = re.sub(r"\D", "", raw)
    if raw.startswith("+"): return "+" + digits
    if len(digits) == 10 and digits[0] in "6789": return "+91 " + digits
    if len(digits) == 11 and digits.startswith("0"): return "+91 " + digits[1:]
    if len(digits) == 12 and digits.startswith("91"): return "+" + digits
    return raw

def is_address(t):
    low = t.lower()
    if any(k in low for k in ADDR_KW): return True
    return bool(PIN.search(t)) and len(t) > 8

def looks_like_name(t):
    words = t.split()
    if not (1 <= len(words) <= 4) or not (3 <= len(t) <= 40): return False
    if not all(c.isalpha() or c in " .'-" for c in t): return False
    return all(w[0].isupper() or len(w) <= 2 for w in words)

def parse(lines):  # lines: list of (text, height, y)
    joined = "\n".join(t for t, _, _ in lines)
    emails = list(dict.fromkeys(m.lower() for m in EMAIL.findall(joined)))
    websites = list(dict.fromkeys(WEB.findall(joined)))
    gstin = (GSTIN.findall(joined.upper()) or [""])[0]
    phones = []
    for raw in PHONE_CAND.findall(joined):
        d = re.sub(r"\D", "", raw)
        if 7 <= len(d) <= 15: phones.append(normalize_phone(raw))
    phones = list(dict.fromkeys(phones))
    address = ", ".join(t for t, _, _ in lines if is_address(t))
    consumed = set()
    for i, (t, _, _) in enumerate(lines):
        digits = sum(c.isdigit() for c in t); letters = sum(c.isalpha() for c in t)
        if any(e in t.lower() for e in emails) or "www." in t.lower() or "http" in t.lower() \
           or (gstin and gstin in t.upper()) or (digits >= 7 and digits > letters * 2) or is_address(t):
            consumed.add(i)
    cands = [(t, h, y) for i, (t, h, y) in enumerate(lines) if i not in consumed]
    title = next((t for t, _, _ in cands if any(k in t.lower() for k in TITLE_KW) and len(t) < 60), "")
    company = next((t for t, _, _ in cands if any(m in t.lower() for m in COMPANY_MARKERS) and t != title), "")
    if not company and emails:
        domain = emails[0].split("@")[-1]
        if domain not in FREE_MAIL: company = domain.split(".")[0].capitalize()
    pool = [(t, h, y) for t, h, y in cands if t != title and t != company and looks_like_name(t)]
    name = max(pool, key=lambda x: x[1] * 2 + x[2])[0] if pool else ""
    parts = name.split()
    first = " ".join(parts[:-1]) if len(parts) >= 2 else name
    last = parts[-1] if len(parts) >= 2 else ""
    return dict(first=first, last=last, title=title, company=company, phones=phones,
                emails=emails, websites=websites, address=address, gstin=gstin)

CASES = [
 ("Indian sales card", [("Priya Sharma",.09,.82),("Senior Sales Manager",.04,.74),
   ("BrightPath Technologies Pvt Ltd",.05,.66),("+91 98200 12345",.04,.40),
   ("priya.sharma@brightpath.in",.04,.33),("www.brightpath.in",.04,.26),
   ("14 MG Road, Bengaluru 560001",.035,.18)],
  dict(first="Priya", last="Sharma", title="Senior Sales Manager",
       company="BrightPath Technologies Pvt Ltd", phones=["+919820012345"],
       emails=["priya.sharma@brightpath.in"])),
 ("Founder, domain-derived company", [("Arjun Mehta",.09,.8),("Founder",.04,.72),
   ("arjun@finlytics.com",.04,.4),("98110 22334",.04,.3)],
  dict(first="Arjun", last="Mehta", company="Finlytics", phones=["+91 9811022334"])),
 ("Trader with GSTIN", [("Ravi Kumar",.09,.8),("Proprietor",.04,.72),
   ("Ravi Traders",.05,.64),("GSTIN: 29ABCDE1234F1Z5",.04,.3),
   ("ravi@ravitraders.in",.04,.25),("080 4155 6677",.04,.2)],
  dict(first="Ravi", last="Kumar", gstin="29ABCDE1234F1Z5", emails=["ravi@ravitraders.in"])),
 ("US card", [("John Carter",.09,.82),("VP Sales",.04,.74),("Northwind Systems Inc",.05,.66),
   ("+1 (415) 555-0132",.04,.4),("j.carter@northwind.com",.04,.33)],
  dict(first="John", last="Carter", title="VP Sales", company="Northwind Systems Inc",
       phones=["+14155550132"])),
 ("Minimal card, gmail", [("Sara Thomas",.09,.8),("sara.thomas@gmail.com",.04,.4),("98470 11223",.04,.3)],
  dict(first="Sara", last="Thomas", phones=["+91 9847011223"])),
]

failed = 0
for name, lines, expect in CASES:
    got = parse(lines)
    for k, v in expect.items():
        ok = got.get(k) == v
        print(f"{'PASS' if ok else 'FAIL'}  {name} :: {k} = {got.get(k)!r} (want {v!r})")
        failed += 0 if ok else 1
    if name.startswith("Minimal") and got["company"].lower() == "gmail":
        print("FAIL  Minimal card :: gmail became company"); failed += 1
print(f"\n{'ALL PASS' if failed == 0 else str(failed) + ' FAILURES'}")
raise SystemExit(1 if failed else 0)
