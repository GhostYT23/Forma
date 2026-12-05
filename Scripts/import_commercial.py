"""Build Forma's offline barcode index from the Open Food Facts world TSV.GZ export."""
import argparse
import gzip
from pathlib import Path

NUTRIENTS = (
    "energy-kcal energy-kj energy fat saturated-fat monounsaturated-fat polyunsaturated-fat "
    "carbohydrates sugars fiber proteins salt sodium cholesterol calcium iron magnesium phosphorus "
    "potassium zinc copper manganese vitamin-b1 vitamin-b2 vitamin-pp pantothenic-acid vitamin-b6 "
    "vitamin-c vitamin-b12 biotin vitamin-d selenium iodine"
).split()
FIELDS = ["product_name", "brands", "allergens"] + [n + "_100g" for n in NUTRIENTS]


def canonical(code):
    if len(code) not in (8, 12, 13) or not code.isascii() or not code.isdigit():
        return None
    weighted = sum(int(digit) * (3 if i % 2 == 0 else 1)
                   for i, digit in enumerate(reversed(code[:-1])))
    if (-weighted) % 10 != int(code[-1]):
        return None
    return code.zfill(13) if len(code) == 12 else code


def build(archive, destination):
    rows = {}
    with gzip.open(archive, "rt", encoding="utf-8") as source:
        header = source.readline().rstrip("\r\n").split("\t")
        indices = [header.index(field) for field in FIELDS]
        country, code_col = map(header.index, ("countries_tags", "code"))
        generic, modified = map(header.index, ("generic_name", "last_modified_t"))
        for line in source:
            columns = line.rstrip("\r\n").split("\t")
            if len(columns) != len(header):
                continue
            code = columns[code_col]
            # Include products sold in Italy and codes issued by GS1 Italy.
            if not (len(code) == 13 and "800" <= code[:3] <= "839"
                    or "en:italy" in columns[country].split(",")):
                continue
            code = canonical(code)
            if code is None:
                continue
            values = [columns[i].strip() for i in indices]
            values[0] = values[0] or columns[generic].strip()
            if not values[0]:
                continue
            timestamp = int(columns[modified] or 0)
            if code not in rows or timestamp >= rows[code][0]:
                rows[code] = timestamp, "\t".join(values).rstrip("\t")
    if not rows:
        raise ValueError("No matching products")
    destination.mkdir(parents=True, exist_ok=True)
    # A scan maps and searches only the shard named by its check digit.
    for digit in "0123456789":
        path = destination / f"off-it-{digit}.tsv"
        with path.open("w", encoding="utf-8", newline="\n") as out:
            print("\t".join(["code"] + FIELDS), file=out)
            for code in sorted(code for code in rows if code[-1] == digit):
                print(code, rows[code][1], sep="\t", file=out)
    print(f"{len(rows):,} distinct product barcodes written")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--out", type=Path,
                        default=Path(__file__).resolve().parents[1] / "Sources/FormaCore/Resources")
    args = parser.parse_args()
    build(args.archive, args.out)
