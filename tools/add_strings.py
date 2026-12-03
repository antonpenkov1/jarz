#!/usr/bin/env python3
"""Merge new localized keys into Jarz/Localizable.xcstrings.

Edit NEW below and run. Existing keys are left untouched unless
overwrite=True. Languages: ru, sr-Latn, es, it, fr, de (en = key itself).
"""
import json
import os

CATALOG = os.path.join(os.path.dirname(__file__), "..", "Jarz", "Localizable.xcstrings")
LANGS = ["ru", "sr-Latn", "es", "it", "fr", "de"]

# key: [ru, sr-Latn, es, it, fr, de]
NEW = {
 "Currency": ["Валюта","Valuta","Moneda","Valuta","Devise","Währung"],
 "Three-letter code like EUR, when the payment isn't in your main currency.": ["Трёхбуквенный код, например EUR, если оплата не в основной валюте.","Troslovni kod, npr. EUR, kada plaćanje nije u glavnoj valuti.","Código de tres letras como EUR, si el pago no está en tu moneda principal.","Codice di tre lettere come EUR, se il pagamento non è nella valuta principale.","Code à trois lettres comme EUR, si le paiement n’est pas dans votre devise principale.","Dreibuchstabiger Code wie EUR, wenn die Zahlung nicht in deiner Hauptwährung ist."],
 "No %@ rate yet. Open Jarz once while online.": ["Курса %@ пока нет. Откройте Jarz один раз с интернетом.","Još nema kursa za %@. Otvorite Jarz jednom uz internet.","Aún no hay tipo de cambio de %@. Abre Jarz una vez con conexión.","Nessun tasso per %@. Apri Jarz una volta online.","Pas encore de taux pour %@. Ouvrez Jarz une fois en ligne.","Noch kein Kurs für %@. Öffne Jarz einmal mit Internet."],
 "Rate": ["Курс","Kurs","Tipo de cambio","Tasso","Taux","Kurs"],
 "Use the downloaded rate": ["Взять загруженный курс","Koristi preuzeti kurs","Usar el tipo descargado","Usa il tasso scaricato","Utiliser le taux téléchargé","Geladenen Kurs verwenden"],
 "How many %@ is 1 %@": ["Сколько %@ стоит 1 %@","Koliko %@ vredi 1 %@","Cuántos %@ vale 1 %@","Quanti %@ vale 1 %@","Combien de %@ vaut 1 %@","Wie viel %@ ist 1 %@"],
 "No rate yet. Tap to enter it.": ["Курса пока нет. Нажмите, чтобы ввести.","Još nema kursa. Dodirnite da ga unesete.","Aún no hay tipo. Toca para introducirlo.","Nessun tasso. Tocca per inserirlo.","Pas encore de taux. Touchez pour le saisir.","Noch kein Kurs. Tippe, um ihn einzugeben."],
 " · your rate": [" · ваш курс"," · vaš kurs"," · tu tipo"," · tuo tasso"," · votre taux"," · dein Kurs"],
}


def main(overwrite: bool = False):
    with open(CATALOG, encoding="utf-8") as f:
        catalog = json.load(f)
    strings = catalog["strings"]
    added = skipped = 0
    for key, values in NEW.items():
        if key in strings and not overwrite:
            skipped += 1
            continue
        strings[key] = {
            "extractionState": "manual",
            "localizations": {
                lang: {"stringUnit": {"state": "translated", "value": value}}
                for lang, value in zip(LANGS, values)
            },
        }
        added += 1
    with open(CATALOG, "w", encoding="utf-8") as f:
        json.dump(catalog, f, ensure_ascii=False, indent=2, sort_keys=True)
    print(f"added {added}, skipped {skipped}, total {len(strings)}")


if __name__ == "__main__":
    main()
