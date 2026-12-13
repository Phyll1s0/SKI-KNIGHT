"""Set the optional local QA panel PIN. Never accept a PIN on the command line."""
from getpass import getpass
import hashlib
from pathlib import Path
import secrets
import tempfile


def main():
    pin = getpass("New local PIN (6-16 digits): ")
    if not (6 <= len(pin) <= 16 and pin.isascii() and pin.isdigit()):
        raise SystemExit("Use 6-16 digits.")
    if pin != getpass("Confirm: "):
        raise SystemExit("PINs differ. Nothing changed.")
    target = Path(__file__).resolve().parents[1] / ".trail-lab.cfg"
    salt = secrets.token_hex(16)
    checksum = hashlib.sha256(f"{salt}:{pin}".encode()).hexdigest()
    with tempfile.NamedTemporaryFile(
        mode="w", encoding="ascii", dir=target.parent, prefix=".lab-", suffix=".tmp", delete=False
    ) as pending:
        pending.write(f'[access]\nsalt="{salt}"\nverifier="{checksum}"\n')
    Path(pending.name).replace(target)
    print("Local QA PIN set.")


if __name__ == "__main__":
    main()
