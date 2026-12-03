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
 "Log expense": ["Записать трату","Zapiši trošak","Registrar gasto","Registra spesa","Enregistrer une dépense","Ausgabe erfassen"],
 "Adds an expense to a jar. Use it in a Wallet transaction automation to log Apple Pay payments automatically.": [
  "Добавляет трату в копилку. Используйте в автоматизации «Транзакция», чтобы оплаты Apple Pay записывались сами.",
  "Dodaje trošak u teglu. Koristite ga u automatizaciji „Transakcija“ da se Apple Pay plaćanja beleže sama.",
  "Añade un gasto a un tarro. Úsalo en una automatización de Transacción para registrar los pagos con Apple Pay automáticamente.",
  "Aggiunge una spesa a un barattolo. Usala in un’automazione Transazione per registrare in automatico i pagamenti Apple Pay.",
  "Ajoute une dépense à un bocal. Utilisez-la dans une automatisation Transaction pour enregistrer automatiquement les paiements Apple Pay.",
  "Fügt einem Topf eine Ausgabe hinzu. In einer Transaktions-Automation genutzt, werden Apple-Pay-Zahlungen automatisch erfasst."],
 "Merchant": ["Магазин","Prodavac","Comercio","Esercente","Commerçant","Händler"],
 "Jar": ["Копилка","Tegla","Tarro","Barattolo","Bocal","Topf"],
 "Nothing to log: the amount is zero.": ["Нечего записывать: сумма нулевая.","Nema šta da se zapiše: iznos je nula.","Nada que registrar: el importe es cero.","Niente da registrare: l’importo è zero.","Rien à enregistrer : le montant est nul.","Nichts zu erfassen: Der Betrag ist null."],
 "Which jar is this for?": ["В какую копилку?","U koju teglu?","¿Para qué tarro es?","Per quale barattolo?","Pour quel bocal ?","Für welchen Topf?"],
 "Which jar is %@ for?": ["В какую копилку записать %@?","U koju teglu ide %@?","¿A qué tarro va %@?","In quale barattolo va %@?","Dans quel bocal mettre %@ ?","In welchen Topf gehört %@?"],
 "%@ saved as unsorted. Pick a jar for it in Jarz.": ["%@ ждёт разбора. Выберите копилку в Jarz.","%@ čeka razvrstavanje. Izaberite teglu u Jarz-u.","%@ quedó sin clasificar. Elige un tarro en Jarz.","%@ è in attesa. Scegli un barattolo in Jarz.","%@ est en attente. Choisissez un bocal dans Jarz.","%@ wartet auf Zuordnung. Wähle einen Topf in Jarz."],
 "Logged %@ to %@.": ["Записано %@ в «%@».","Zapisano %@ u „%@“.","Registrado %@ en %@.","Registrato %@ in %@.","%@ enregistré dans %@.","%@ in %@ erfasst."],
 "Remember the jar for this merchant": ["Запомнить копилку для магазина","Zapamti teglu za ovog prodavca","Recordar el tarro para este comercio","Ricorda il barattolo per questo esercente","Retenir le bocal pour ce commerçant","Topf für diesen Händler merken"],
 "Card payment": ["Оплата картой","Plaćanje karticom","Pago con tarjeta","Pagamento con carta","Paiement par carte","Kartenzahlung"],
 "Swipe left to drop a payment you don't want to log.": ["Смахните влево, чтобы убрать оплату, которую не нужно записывать.","Prevucite ulevo da uklonite plaćanje koje ne želite da zapišete.","Desliza a la izquierda para descartar un pago que no quieras registrar.","Scorri a sinistra per scartare un pagamento da non registrare.","Balayez vers la gauche pour écarter un paiement à ne pas enregistrer.","Nach links wischen, um eine Zahlung zu verwerfen."],
 "Unsorted payments": ["Неразобранные оплаты","Nerazvrstana plaćanja","Pagos sin clasificar","Pagamenti da smistare","Paiements à trier","Nicht zugeordnete Zahlungen"],
 "%@ a day until %@": ["%@ в день до %@","%@ dnevno do %@","%@ al día hasta el %@","%@ al giorno fino al %@","%@ par jour jusqu’au %@","%@ pro Tag bis %@"],
 " · spending fast": [" · уходит быстро"," · troši se brzo"," · se gasta rápido"," · si spende in fretta"," · ça part vite"," · geht schnell weg"],
 "%lld unsorted payments": ["Неразобранных оплат: %lld","Nerazvrstanih plaćanja: %lld","%lld pagos sin clasificar","%lld pagamenti da smistare","%lld paiements à trier","%lld nicht zugeordnete Zahlungen"],
 "Daily limit until payday": ["Лимит в день до зарплаты","Dnevni limit do plate","Límite diario hasta el cobro","Limite giornaliero fino allo stipendio","Limite par jour jusqu’à la paie","Tageslimit bis zum Zahltag"],
 "Shown under the jar on the main screen": ["Показывается под копилкой на главном экране","Prikazuje se ispod tegle na glavnom ekranu","Se muestra bajo el tarro en la pantalla principal","Mostrato sotto il barattolo nella schermata principale","Affiché sous le bocal sur l’écran principal","Wird unter dem Topf auf dem Startbildschirm angezeigt"],
 "Note or #tag (optional)": ["Заметка или #метка (необязательно)","Beleška ili #oznaka (opciono)","Nota o #etiqueta (opcional)","Nota o #tag (facoltativo)","Note ou #étiquette (facultatif)","Notiz oder #Tag (optional)"],
 "%lld times": ["%lld раз","%lld puta","%lld veces","%lld volte","%lld fois","%lld-mal"],
 "Most spent on %@: %@": ["Больше всего %@: %@","Najviše %@: %@","Día de más gasto, %@: %@","Spesa maggiore il %@: %@","Plus grosse dépense le %@ : %@","Am meisten am %@: %@"],
 "By week": ["По неделям","Po nedeljama","Por semana","Per settimana","Par semaine","Pro Woche"],
 "By day": ["По дням","Po danima","Por día","Per giorno","Par jour","Pro Tag"],
 "Tags": ["Метки","Oznake","Etiquetas","Tag","Étiquettes","Tags"],
 "Day": ["День","Dan","Día","Giorno","Jour","Tag"],
 "Spent": ["Потрачено","Potrošeno","Gastado","Speso","Dépensé","Ausgegeben"],
 "New template": ["Новый шаблон","Novi šablon","Nueva plantilla","Nuovo modello","Nouveau modèle","Neue Vorlage"],
 "A template fills the form in one tap. Write a percent of the salary (5%) or an amount (3000) for each jar, and pick a jar for the rest.": [
  "Шаблон заполняет форму одним нажатием. Для каждой копилки укажите процент от зарплаты (5%) или сумму (3000) и выберите копилку для остатка.",
  "Šablon popunjava formu jednim dodirom. Za svaku teglu upišite procenat plate (5%) ili iznos (3000) i izaberite teglu za ostatak.",
  "Una plantilla rellena el formulario con un toque. Escribe un porcentaje del sueldo (5%) o un importe (3000) para cada tarro y elige un tarro para el resto.",
  "Un modello compila il modulo con un tocco. Scrivi una percentuale dello stipendio (5%) o un importo (3000) per ogni barattolo e scegli dove va il resto.",
  "Un modèle remplit le formulaire en un geste. Indiquez un pourcentage du salaire (5%) ou un montant (3000) pour chaque bocal, puis choisissez où va le reste.",
  "Eine Vorlage füllt das Formular mit einem Tippen. Gib für jeden Topf einen Prozentsatz des Gehalts (5%) oder einen Betrag (3000) an und wähle einen Topf für den Rest."],
 "Templates": ["Шаблоны","Šabloni","Plantillas","Modelli","Modèles","Vorlagen"],
 "rest → %@": ["остаток → %@","ostatak → %@","resto → %@","resto → %@","reste → %@","Rest → %@"],
 "Template name": ["Название шаблона","Naziv šablona","Nombre de la plantilla","Nome del modello","Nom du modèle","Name der Vorlage"],
 "rest": ["остаток","ostatak","resto","resto","reste","Rest"],
 "0 or 5%": ["0 или 5%","0 ili 5%","0 o 5%","0 o 5%","0 ou 5%","0 oder 5%"],
 "The rest goes to": ["Остаток в","Ostatak ide u","El resto va a","Il resto va in","Le reste va dans","Der Rest geht an"],
 "Nowhere": ["Никуда","Nigde","Ninguno","Nessuno","Nulle part","Nirgendwohin"],
 "Template": ["Шаблон","Šablon","Plantilla","Modello","Modèle","Vorlage"],
 "Enter the salary first: this template uses percents or the rest.": ["Сначала введите зарплату: в шаблоне есть проценты или остаток.","Prvo unesite platu: šablon koristi procente ili ostatak.","Primero introduce el sueldo: esta plantilla usa porcentajes o el resto.","Prima inserisci lo stipendio: il modello usa percentuali o il resto.","Saisissez d’abord le salaire : ce modèle utilise des pourcentages ou le reste.","Gib zuerst das Gehalt ein: Die Vorlage nutzt Prozente oder den Rest."],
 "Add template": ["Добавить шаблон","Dodaj šablon","Añadir plantilla","Aggiungi modello","Ajouter un modèle","Vorlage hinzufügen"],
 "Open the Shortcuts app, go to Automation and tap +.": ["Откройте приложение «Команды», вкладку «Автоматизация» и нажмите +.","Otvorite aplikaciju Prečice, idite na Automatizacija i dodirnite +.","Abre la app Atajos, ve a Automatización y toca +.","Apri l’app Comandi, vai su Automazione e tocca +.","Ouvrez l’app Raccourcis, allez dans Automatisation et touchez +.","Öffne die Kurzbefehle-App, gehe zu Automation und tippe auf +."],
 "Choose Transaction, select your cards and pick Run Immediately.": ["Выберите «Транзакция», отметьте свои карты и включите «Запускать сразу».","Izaberite Transakcija, označite kartice i izaberite Pokreni odmah.","Elige Transacción, selecciona tus tarjetas y marca Ejecutar inmediatamente.","Scegli Transazione, seleziona le carte e imposta Esegui subito.","Choisissez Transaction, sélectionnez vos cartes et Exécuter immédiatement.","Wähle Transaktion, markiere deine Karten und wähle Sofort ausführen."],
 "Create a new blank automation and add the Jarz action Log expense.": ["Создайте пустую автоматизацию и добавьте действие Jarz «Записать трату».","Napravite praznu automatizaciju i dodajte Jarz radnju Zapiši trošak.","Crea una automatización en blanco y añade la acción de Jarz Registrar gasto.","Crea un’automazione vuota e aggiungi l’azione Jarz Registra spesa.","Créez une automatisation vide et ajoutez l’action Jarz Enregistrer une dépense.","Erstelle eine leere Automation und füge die Jarz-Aktion Ausgabe erfassen hinzu."],
 "Set Amount to Shortcut Input → Amount and Merchant to Shortcut Input → Merchant. Leave Jar empty.": ["В поле «Сумма» выберите «Ввод команды» → «Сумма», в поле «Магазин» выберите «Ввод команды» → «Продавец». Копилку оставьте пустой.","Za Iznos izaberite Ulaz prečice → Iznos, a za Prodavca Ulaz prečice → Prodavac. Teglu ostavite praznu.","En Importe elige Entrada del atajo → Importe y en Comercio Entrada del atajo → Comercio. Deja Tarro vacío.","In Importo scegli Input comando → Importo e in Esercente Input comando → Esercente. Lascia vuoto Barattolo.","Pour Montant choisissez Entrée du raccourci → Montant, pour Commerçant Entrée du raccourci → Commerçant. Laissez Bocal vide.","Setze Betrag auf Kurzbefehleingabe → Betrag und Händler auf Kurzbefehleingabe → Händler. Lass Topf leer."],
 "Open Shortcuts": ["Открыть «Команды»","Otvori Prečice","Abrir Atajos","Apri Comandi","Ouvrir Raccourcis","Kurzbefehle öffnen"],
 "Setup, once": ["Настройка, один раз","Podešavanje, jednom","Configuración, una vez","Configurazione, una volta","Réglage, une seule fois","Einrichtung, einmalig"],
 "After each Apple Pay payment Jarz asks which jar it belongs to and remembers the answer for that merchant. If it can't ask, the payment waits on the main screen as unsorted.": [
  "После каждой оплаты Apple Pay Jarz спросит, в какую копилку её записать, и запомнит ответ для этого магазина. Если спросить не получится, оплата будет ждать на главном экране.",
  "Posle svakog Apple Pay plaćanja Jarz pita u koju teglu ide i pamti odgovor za tog prodavca. Ako ne može da pita, plaćanje čeka na glavnom ekranu.",
  "Tras cada pago con Apple Pay, Jarz pregunta a qué tarro pertenece y recuerda la respuesta para ese comercio. Si no puede preguntar, el pago espera en la pantalla principal.",
  "Dopo ogni pagamento Apple Pay, Jarz chiede a quale barattolo appartiene e ricorda la risposta per quell’esercente. Se non può chiedere, il pagamento attende nella schermata principale.",
  "Après chaque paiement Apple Pay, Jarz demande à quel bocal il appartient et retient la réponse pour ce commerçant. S’il ne peut pas demander, le paiement attend sur l’écran principal.",
  "Nach jeder Apple-Pay-Zahlung fragt Jarz, zu welchem Topf sie gehört, und merkt sich die Antwort für diesen Händler. Kann es nicht fragen, wartet die Zahlung auf dem Startbildschirm."],
 "No merchants yet.": ["Магазинов пока нет.","Još nema prodavaca.","Aún no hay comercios.","Ancora nessun esercente.","Aucun commerçant pour l’instant.","Noch keine Händler."],
 "Remembered merchants": ["Запомненные магазины","Zapamćeni prodavci","Comercios recordados","Esercenti ricordati","Commerçants retenus","Gemerkte Händler"],
 "Forget": ["Забыть","Zaboravi","Olvidar","Dimentica","Oublier","Vergessen"],
 "Swipe left to forget a merchant; Jarz will ask again next time.": ["Смахните влево, чтобы забыть магазин. В следующий раз Jarz спросит снова.","Prevucite ulevo da zaboravite prodavca. Sledeći put Jarz će ponovo pitati.","Desliza a la izquierda para olvidar un comercio. Jarz volverá a preguntar.","Scorri a sinistra per dimenticare un esercente. Jarz chiederà di nuovo.","Balayez vers la gauche pour oublier un commerçant. Jarz redemandera.","Nach links wischen, um einen Händler zu vergessen. Jarz fragt dann erneut."],
 "Apple Pay": ["Apple Pay","Apple Pay","Apple Pay","Apple Pay","Apple Pay","Apple Pay"],
 "Log Apple Pay payments": ["Записывать оплаты Apple Pay","Beleži Apple Pay plaćanja","Registrar pagos con Apple Pay","Registra pagamenti Apple Pay","Enregistrer les paiements Apple Pay","Apple-Pay-Zahlungen erfassen"],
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
