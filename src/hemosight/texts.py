"""Messages shown to health workers. Kinyarwanda drafts: a native speaker must check them."""

ADVICE = {
    "likely_anemic": {
        "en": "Likely anemic. Refer the child for a blood test (hemoglobin).",
        "rw": "Birashoboka ko umwana afite amaraso make. Mwohereze kwa muganga bamupime amaraso (hemoglobine).",
    },
    "likely_not_anemic": {
        "en": "Likely not anemic. If the child shows signs of illness, follow the usual referral rules.",
        "rw": "Birashoboka ko umwana nta maraso make afite. Niba agaragaza ibimenyetso by'uburwayi, kurikiza amabwiriza asanzwe yo kohereza umurwayi.",
    },
    "retake": {
        "en": "Please take the photo again.",
        "rw": "Ongera ufotore.",
    },
}
NOTE = {
    "en": "This is a screening aid, not a diagnosis. Only a blood test confirms anemia.",
    "rw": "Iki ni igikoresho gifasha gusuzuma, si isuzuma rya nyuma. Ikizamini cy'amaraso ni cyo cyonyine cyemeza amaraso make.",
}
PROBLEM_TEXT = {
    "box_too_small": {"en": "The box around the eyelid is too small. Move closer or draw a bigger box.",
                      "rw": "Agasanduku kazengurutse igihenehene ni gato cyane. Egera cyangwa ushushanye agasanduku kanini."},
    "too_dark": {"en": "The photo is too dark. Take it again in daylight.",
                 "rw": "Ifoto yijimye cyane. Ongera uyifate ku manywa ahari urumuri."},
    "too_bright": {"en": "The photo is too bright. Avoid direct sun or flash.",
                   "rw": "Ifoto ifite urumuri rwinshi cyane. Irinde izuba ryinshi cyangwa flash."},
    "blurry": {"en": "The photo is blurry. Hold the phone still and tap to focus.",
               "rw": "Ifoto ntigaragara neza. Fata telefone neza utanyeganyega, ukande kugira ngo ifoto isobanuke."},
    "no_conjunctiva": {"en": "No inner eyelid was found in the box. Pull the lower eyelid down and draw the box around the pink part.",
                       "rw": "Nta gice cy'imbere cy'igihenehene kibonetse. Manura igihenehene cyo hasi hanyuma ushushanye agasanduku ku gice cy'iroza."},
    "not_red_tissue": {"en": "The selected area does not look like the inner eyelid. Draw the box around the pink part inside the lower eyelid.",
                       "rw": "Igice wahisemo ntigisa n'imbere y'igihenehene. Shushanya agasanduku ku gice cy'iroza kiri imbere mu gihenehene cyo hasi."},
    "eyelid_not_found": {"en": "The inner eyelid was not found. Pull the lower eyelid down so the pink part shows, or draw a box around it.",
                         "rw": "Igice cy'imbere cy'igihenehene nticyabonetse. Manura igihenehene cyo hasi kugira ngo igice cy'iroza kigaragare, cyangwa ushushanye agasanduku kuri cyo."},
    "not_an_image":{"en": "The file is not a photo we can read.", "rw": "Iyi dosiye si ifoto ishobora gusomwa."},
}
