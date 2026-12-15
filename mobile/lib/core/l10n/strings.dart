// All screen text in English (en) and Kinyarwanda (rw).
//
// The Kinyarwanda texts are first drafts: a native-speaking teammate must check every
// `rw` entry before the app is shown to health workers (docs/06_mobile_system_design.md).
// Placeholders: {n}, {d}, {s}.

const Map<String, Map<String, String>> strings = {
  // ---- general
  'app_name': {'en': 'HemoSight', 'rw': 'HemoSight'},
  'tagline': {'en': 'Anemia screening for children', 'rw': 'Gusuzuma amaraso make ku bana'},
  'next': {'en': 'Next', 'rw': 'Komeza'},
  'back': {'en': 'Back', 'rw': 'Subira inyuma'},
  'skip': {'en': 'Skip', 'rw': 'Simbuka'},
  'get_started': {'en': 'Get started', 'rw': 'Tangira'},
  'continue': {'en': 'Continue', 'rw': 'Komeza'},
  'save': {'en': 'Save', 'rw': 'Bika'},
  'cancel': {'en': 'Cancel', 'rw': 'Reka'},
  'done': {'en': 'Done', 'rw': 'Ndangije'},
  'close': {'en': 'Close', 'rw': 'Funga'},
  'months_short': {'en': '{n} mo', 'rw': 'Amezi {n}'},
  'months_long': {'en': '{n} months', 'rw': 'amezi {n}'},
  'today': {'en': 'Today', 'rw': 'Uyu munsi'},
  'yesterday': {'en': 'Yesterday', 'rw': 'Ejo hashize'},
  'days_ago': {'en': '{n} days ago', 'rw': 'Hashize iminsi {n}'},
  'english': {'en': 'English', 'rw': 'Icyongereza'},
  'kinyarwanda': {'en': 'Kinyarwanda', 'rw': 'Ikinyarwanda'},

  // ---- onboarding
  'ob1_title': {'en': 'Check for anemia\nwith one photo', 'rw': 'Suzuma amaraso make\nukoresheje ifoto imwe'},
  'ob1_body': {
    'en': 'HemoSight looks at the inside of a child\'s lower eyelid and tells you whether a blood test is needed.',
    'rw': 'HemoSight ireba imbere mu gihenehene cyo hasi cy\'umwana, ikakubwira niba agomba gupimwa amaraso.'
  },
  'ob2_title': {'en': 'Take a clear photo', 'rw': 'Fata ifoto igaragara neza'},
  'ob2_body': {
    'en': 'Use daylight and no flash. Gently pull the lower eyelid down so the pink inner part shows.',
    'rw': 'Koresha urumuri rw\'umunsi, nta flash. Manura buhoro igihenehene cyo hasi kugira ngo igice cy\'iroza kigaragare.'
  },
  'ob3_title': {'en': 'Private by design', 'rw': 'Ibanga ryubahirizwa'},
  'ob3_body': {
    'en': 'No names are asked. The photo is deleted right after the check. Everything stays on this phone and works without internet.',
    'rw': 'Nta mazina abazwa. Ifoto isibwa ako kanya nyuma yo gusuzuma. Byose biguma kuri iyi telefone kandi bikora nta interineti.'
  },
  'ob4_title': {'en': 'A guide, not a diagnosis', 'rw': 'Ni ubufasha, si isuzuma rya muganga'},
  'ob4_body': {
    'en': 'Only a blood test confirms anemia. When in doubt, refer the child to the health centre.',
    'rw': 'Ikizamini cy\'amaraso ni cyo cyonyine cyemeza amaraso make. Niba ushidikanya, ohereza umwana ku kigo nderabuzima.'
  },

  // ---- setup
  'setup_step': {'en': 'Step {n} of 3', 'rw': 'Intambwe {n} kuri 3'},
  'setup_area_title': {'en': 'Where do you work?', 'rw': 'Ukorera he?'},
  'setup_area_body': {
    'en': 'Add the villages you visit. You will pick one for each child.',
    'rw': 'Andika imidugudu usura. Uzahitamo umwe kuri buri mwana.'
  },
  'sector': {'en': 'Sector', 'rw': 'Umurenge'},
  'cell': {'en': 'Cell', 'rw': 'Akagari'},
  'villages': {'en': 'Villages', 'rw': 'Imidugudu'},
  'village': {'en': 'Village', 'rw': 'Umudugudu'},
  'village_hint': {'en': 'Village name', 'rw': 'Izina ry\'umudugudu'},
  'add': {'en': 'Add', 'rw': 'Ongeraho'},
  'add_village_first': {'en': 'Add at least one village.', 'rw': 'Ongeraho nibura umudugudu umwe.'},
  'setup_pin_title': {'en': 'Create your PIN', 'rw': 'Hitamo umubare w\'ibanga'},
  'setup_pin_body': {'en': 'You will use these 4 digits to open HemoSight.', 'rw': 'Uzakoresha iyi mibare 4 ufungura HemoSight.'},
  'confirm_pin': {'en': 'Enter the same PIN again', 'rw': 'Ongera wandike uwo mubare'},
  'pin_mismatch': {'en': 'The PINs do not match. Try again.', 'rw': 'Imibare ntihura. Ongera ugerageze.'},
  'setup_sup_title': {'en': 'Supervisor PIN', 'rw': 'Umubare w\'ibanga w\'umugenzuzi'},
  'setup_sup_body': {
    'en': 'Hand the phone to your supervisor to choose a different 4-digit PIN. It opens the supervisor dashboard.',
    'rw': 'Ha telefone umugenzuzi wawe ahitemo undi mubare w\'ibanga w\'imibare 4. Ufungura imbonerahamwe y\'umugenzuzi.'
  },
  'sup_pin_same': {'en': 'Choose a PIN different from the health worker\'s.', 'rw': 'Hitamo umubare utandukanye n\'uw\'umujyanama.'},
  'setup_done_title': {'en': 'You are all set', 'rw': 'Byose biteguye'},
  'setup_done_body': {
    'en': 'HemoSight is ready. Data stays on this phone only.',
    'rw': 'HemoSight iriteguye. Amakuru aguma kuri iyi telefone gusa.'
  },

  // ---- lock
  'lock_title': {'en': 'Welcome back', 'rw': 'Murakaza neza'},
  'lock_body': {'en': 'Enter your PIN', 'rw': 'Andika umubare w\'ibanga'},
  'pin_wrong': {'en': 'Wrong PIN. Try again.', 'rw': 'Umubare si wo. Ongera ugerageze.'},
  'locked_wait': {'en': 'Too many tries. Wait {s} s.', 'rw': 'Wagerageje kenshi. Tegereza amasegonda {s}.'},

  // ---- navigation
  'nav_home': {'en': 'Home', 'rw': 'Ahabanza'},
  'nav_followups': {'en': 'Follow-ups', 'rw': 'Gukurikirana'},
  'nav_history': {'en': 'History', 'rw': 'Amateka'},
  'nav_insights': {'en': 'Insights', 'rw': 'Imibare'},

  // ---- home
  'greet_morning': {'en': 'Good morning', 'rw': 'Mwaramutse'},
  'greet_afternoon': {'en': 'Good afternoon', 'rw': 'Mwiriwe'},
  'greet_evening': {'en': 'Good evening', 'rw': 'Mwiriwe'},
  'this_month': {'en': 'This month', 'rw': 'Uku kwezi'},
  'screened': {'en': 'Screened', 'rw': 'Abasuzumwe'},
  'children_screened': {'en': 'children screened', 'rw': 'abana basuzumwe'},
  'referred': {'en': 'Referred', 'rw': 'Aboherejwe'},
  'followups_due': {'en': 'Follow-ups due', 'rw': 'Abo gukurikirana'},
  'overdue_n': {'en': '{n} overdue', 'rw': '{n} byarenze igihe'},
  'new_screening': {'en': 'New screening', 'rw': 'Isuzuma rishya'},
  'new_screening_sub': {'en': 'One photo of the inner lower eyelid', 'rw': 'Ifoto imwe y\'imbere mu gihenehene cyo hasi'},
  'recent': {'en': 'Recent screenings', 'rw': 'Amasuzuma aheruka'},
  'see_all': {'en': 'See all', 'rw': 'Reba byose'},
  'no_screenings': {'en': 'No screenings yet', 'rw': 'Nta suzuma rirakorwa'},
  'no_screenings_body': {'en': 'Start your first screening. It takes about a minute.', 'rw': 'Tangira isuzuma rya mbere. Bifata nk\'umunota umwe.'},
  'offline_badge': {'en': 'Offline · on this phone', 'rw': 'Nta interineti · kuri telefone'},

  // ---- child form
  'child_title': {'en': 'About the child', 'rw': 'Amakuru y\'umwana'},
  'child_body': {'en': 'No name needed. The code helps you find the child again.', 'rw': 'Nta zina rikenewe. Kode igufasha kongera kubona umwana.'},
  'child_code': {'en': 'Child code (optional)', 'rw': 'Kode y\'umwana (si ngombwa)'},
  'child_code_hint': {'en': 'From the health card', 'rw': 'Iri ku ikarita y\'ubuzima'},
  'age': {'en': 'Age', 'rw': 'Imyaka'},
  'age_range': {'en': 'For children 6 to 59 months old.', 'rw': 'Ni iy\'abana bafite amezi 6 kugeza kuri 59.'},
  'sex': {'en': 'Sex', 'rw': 'Igitsina'},
  'girl': {'en': 'Girl', 'rw': 'Umukobwa'},
  'boy': {'en': 'Boy', 'rw': 'Umuhungu'},
  'choose_sex': {'en': 'Choose girl or boy.', 'rw': 'Hitamo umukobwa cyangwa umuhungu.'},
  'continue_photo': {'en': 'Continue to photo', 'rw': 'Komeza ku ifoto'},

  // ---- photo guide
  'guide_title': {'en': 'Take the photo', 'rw': 'Fata ifoto'},
  'tip_light': {'en': 'Daylight, no flash', 'rw': 'Urumuri rw\'umunsi, nta flash'},
  'tip_light_sub': {'en': 'Face a window or stand outside in the shade.', 'rw': 'Rebana n\'idirishya cyangwa uhagarare hanze mu gicucu.'},
  'tip_pull': {'en': 'Pull the lower eyelid down', 'rw': 'Manura igihenehene cyo hasi'},
  'tip_pull_sub': {'en': 'Gently, with a clean finger, so the pink part shows.', 'rw': 'Buhoro, ukoresheje urutoki rusukuye, igice cy\'iroza kigaragare.'},
  'tip_fill': {'en': 'Hold the phone close', 'rw': 'Egereza telefone'},
  'tip_fill_sub': {'en': 'The eyelid should fill most of the photo. Tap to focus.', 'rw': 'Igihenehene kigomba kuzura igice kinini cy\'ifoto. Kanda ngo isobanuke.'},
  'take_photo': {'en': 'Take photo', 'rw': 'Fata ifoto'},
  'choose_gallery': {'en': 'Choose from gallery', 'rw': 'Hitamo mu mafoto'},
  'retake_count': {'en': 'Attempt {n}', 'rw': 'Igerageza rya {n}'},
  'reading_photo': {'en': 'Opening photo…', 'rw': 'Gufungura ifoto…'},

  // ---- crop
  'crop_title': {'en': 'Mark the eyelid', 'rw': 'Erekana igihenehene'},
  'crop_body': {'en': 'Drag a box around the pink inner eyelid only.', 'rw': 'Shushanya agasanduku ku gice cy\'iroza cy\'imbere mu gihenehene gusa.'},
  'crop_redo': {'en': 'Draw again', 'rw': 'Ongera ushushanye'},
  'crop_hint_empty': {'en': 'Touch and drag on the photo', 'rw': 'Kora ku ifoto ukurure'},
  'check_now': {'en': 'Check now', 'rw': 'Suzuma ubu'},
  'new_photo': {'en': 'New photo', 'rw': 'Indi foto'},

  // ---- analysing
  'analysing': {'en': 'Checking', 'rw': 'Birasuzumwa'},
  'step_quality': {'en': 'Checking photo quality', 'rw': 'Kureba ubwiza bw\'ifoto'},
  'step_find': {'en': 'Finding the inner eyelid', 'rw': 'Gushaka imbere mu gihenehene'},
  'step_model': {'en': 'Assessing for anemia', 'rw': 'Gusuzuma amaraso make'},

  // ---- retake
  'retake_title': {'en': 'Please take the photo again', 'rw': 'Ongera ufate ifoto'},
  'retake_btn': {'en': 'Take again', 'rw': 'Ongera ufate'},
  'p_box_too_small': {'en': 'The box is too small. Move closer or draw a bigger box.', 'rw': 'Agasanduku ni gato cyane. Egera cyangwa ushushanye agasanduku kanini.'},
  'p_too_dark': {'en': 'The photo is too dark. Take it again in daylight.', 'rw': 'Ifoto yijimye cyane. Ongera uyifate ku manywa ahari urumuri.'},
  'p_too_bright': {'en': 'The photo is too bright. Avoid direct sun and flash.', 'rw': 'Ifoto ifite urumuri rwinshi. Irinde izuba ryinshi na flash.'},
  'p_blurry': {'en': 'The photo is blurry. Hold the phone still and tap to focus.', 'rw': 'Ifoto ntisobanutse. Fata telefone neza utanyeganyega, ukande ngo isobanuke.'},
  'p_no_conjunctiva': {'en': 'No inner eyelid found in the box. Pull the eyelid down and box the pink part.', 'rw': 'Nta gice cy\'imbere cy\'igihenehene kibonetse. Manura igihenehene ushushanye ku gice cy\'iroza.'},
  'p_not_red_tissue': {'en': 'This does not look like the inner eyelid. Box only the pink part.', 'rw': 'Ibi ntibisa n\'imbere mu gihenehene. Shushanya ku gice cy\'iroza gusa.'},
  'p_not_an_image': {'en': 'This file is not a photo we can read.', 'rw': 'Iyi dosiye si ifoto ishobora gusomwa.'},

  // ---- result
  'result_refer_title': {'en': 'Refer for a blood test', 'rw': 'Ohereza gupimwa amaraso'},
  'result_refer_sub': {'en': 'Signs of anemia found', 'rw': 'Hagaragaye ibimenyetso by\'amaraso make'},
  'result_ok_title': {'en': 'Likely not anemic', 'rw': 'Birashoboka ko nta maraso make afite'},
  'result_ok_sub': {'en': 'No sign of anemia found', 'rw': 'Nta kimenyetso cy\'amaraso make kibonetse'},
  'confidence': {'en': 'Confidence', 'rw': 'Icyizere'},
  'conf_high': {'en': 'High', 'rw': 'Kinini'},
  'conf_medium': {'en': 'Medium', 'rw': 'Giciriritse'},
  'conf_low': {'en': 'Low: refer if unsure', 'rw': 'Gito: ohereza niba ushidikanya'},
  'next_steps': {'en': 'Next steps', 'rw': 'Ibikurikiraho'},
  'advice_refer': {
    'en': 'Send the child to the health centre for a haemoglobin blood test within 14 days. Show the caregiver the referral slip.',
    'rw': 'Ohereza umwana ku kigo nderabuzima gupimwa amaraso (hemoglobine) mu minsi 14. Ereka umurezi urupapuro rw\'ubwoherezwe.'
  },
  'advice_ok': {
    'en': 'No referral needed for anemia now. If the child is weak, pale or ill, follow the usual referral rules.',
    'rw': 'Nta mpamvu yo kohereza umwana kubera amaraso make ubu. Niba umwana afite intege nke cyangwa arwaye, kurikiza amabwiriza asanzwe yo kohereza.'
  },
  'tell_caregiver': {'en': 'Tell the caregiver', 'rw': 'Bwira umurezi'},
  'say_refer': {
    'en': '"The check shows your child may have too little blood. Please go to the health centre for a blood test."',
    'rw': '"Isuzuma ryerekana ko umwana wawe ashobora kuba afite amaraso make. Mujye ku kigo nderabuzima apimwe amaraso."'
  },
  'say_ok': {
    'en': '"The check shows no sign of too little blood today. Keep giving iron-rich food."',
    'rw': '"Isuzuma ntiryerekanye amaraso make uyu munsi. Mukomeze kumuha ibiryo bikungahaye ku butare."'
  },
  'note_screening': {
    'en': 'Screening aid, not a diagnosis. Only a blood test confirms anemia.',
    'rw': 'Ni ubufasha bwo gusuzuma, si isuzuma rya muganga. Ikizamini cy\'amaraso ni cyo cyemeza.'
  },
  'show_slip': {'en': 'Show referral slip', 'rw': 'Erekana urupapuro rw\'ubwoherezwe'},
  'finish': {'en': 'Finish', 'rw': 'Soza'},
  'saved_deleted': {'en': 'Saved. The photo was deleted.', 'rw': 'Byabitswe. Ifoto yasibwe.'},
  'details': {'en': 'Details', 'rw': 'Ibisobanuro'},
  'probability': {'en': 'Model score', 'rw': 'Amanota ya porogaramu'},
  'threshold': {'en': 'Referral threshold', 'rw': 'Urugero rwo kohereza'},

  // ---- referral slip
  'slip_title': {'en': 'Referral slip', 'rw': 'Urupapuro rw\'ubwoherezwe'},
  'slip_body': {
    'en': 'Please take this child to the health centre for a blood test (haemoglobin).',
    'rw': 'Muzane uyu mwana ku kigo nderabuzima apimwe amaraso (hemoglobine).'
  },
  'slip_code': {'en': 'Child code', 'rw': 'Kode y\'umwana'},
  'slip_no_code': {'en': 'No code', 'rw': 'Nta kode'},
  'slip_screened_on': {'en': 'Screened on', 'rw': 'Yasuzumwe ku wa'},
  'slip_go_before': {'en': 'Go before', 'rw': 'Mujyeyo mbere ya'},
  'slip_reason': {'en': 'Reason', 'rw': 'Impamvu'},
  'slip_reason_text': {'en': 'Possible anemia (eyelid screening)', 'rw': 'Ashobora kuba afite amaraso make (isuzuma ry\'igihenehene)'},

  // ---- follow-ups
  'fu_title': {'en': 'Follow-ups', 'rw': 'Gukurikirana'},
  'fu_due': {'en': 'Due', 'rw': 'Bitegerejwe'},
  'fu_overdue': {'en': 'Overdue', 'rw': 'Byarenze igihe'},
  'fu_done': {'en': 'Done', 'rw': 'Byarangiye'},
  'fu_empty': {'en': 'Nothing here', 'rw': 'Nta kintu kirimo'},
  'fu_empty_body': {'en': 'Children you refer appear here until you record the blood-test result.', 'rw': 'Abana wohereje bagaragara hano kugeza wanditse igisubizo cy\'ikizamini cy\'amaraso.'},
  'referred_on': {'en': 'Referred {d}', 'rw': 'Yoherejwe {d}'},
  'record_outcome': {'en': 'Record outcome', 'rw': 'Andika igisubizo'},
  'enter_hb': {'en': 'Blood-test result', 'rw': 'Igisubizo cy\'ikizamini cy\'amaraso'},
  'enter_hb_body': {'en': 'Enter the haemoglobin from the health centre.', 'rw': 'Andika hemoglobine yatanzwe n\'ikigo nderabuzima.'},
  'hb_label': {'en': 'Haemoglobin (g/dL)', 'rw': 'Hemoglobine (g/dL)'},
  'hb_invalid': {'en': 'Enter a value between 3 and 20.', 'rw': 'Andika umubare uri hagati ya 3 na 20.'},
  'did_not_go': {'en': 'Did not go for the test', 'rw': 'Ntiyagiye gupimwa'},
  'save_result': {'en': 'Save result', 'rw': 'Bika igisubizo'},
  'outcome_anemic': {'en': 'Anemia confirmed', 'rw': 'Amaraso make yemejwe'},
  'outcome_not': {'en': 'Not anemic', 'rw': 'Nta maraso make'},
  'outcome_not_done': {'en': 'Not tested', 'rw': 'Ntiyapimwe'},
  'outcome_pending': {'en': 'Waiting for test', 'rw': 'Ategereje gupimwa'},

  // ---- history
  'history_title': {'en': 'History', 'rw': 'Amateka'},
  'search_code': {'en': 'Search child code', 'rw': 'Shaka kode y\'umwana'},
  'filter_all': {'en': 'All', 'rw': 'Byose'},
  'filter_refer': {'en': 'Referred', 'rw': 'Aboherejwe'},
  'filter_ok': {'en': 'Not anemic', 'rw': 'Nta maraso make'},
  'no_results': {'en': 'No screenings match.', 'rw': 'Nta suzuma rihuye.'},
  'label_refer': {'en': 'Refer', 'rw': 'Kohereza'},
  'label_ok': {'en': 'Not anemic', 'rw': 'Nta maraso make'},

  // ---- insights / supervisor
  'insights_title': {'en': 'Insights', 'rw': 'Imibare'},
  'period_this': {'en': 'This month', 'rw': 'Uku kwezi'},
  'period_last': {'en': 'Last month', 'rw': 'Ukwezi gushize'},
  'period_3m': {'en': '3 months', 'rw': 'Amezi 3'},
  'period_all': {'en': 'All', 'rw': 'Byose'},
  'referral_rate': {'en': 'Referral rate', 'rw': 'Igipimo cyo kohereza'},
  'followup_completion': {'en': 'Follow-up done', 'rw': 'Ikurikirana ryarangiye'},
  'weekly': {'en': 'Screenings per week', 'rw': 'Amasuzuma buri cyumweru'},
  'by_age': {'en': 'By age group', 'rw': 'Hakurikijwe imyaka'},
  'by_sex': {'en': 'By sex', 'rw': 'Hakurikijwe igitsina'},
  'by_village': {'en': 'By village', 'rw': 'Hakurikijwe umudugudu'},
  'girls': {'en': 'Girls', 'rw': 'Abakobwa'},
  'boys': {'en': 'Boys', 'rw': 'Abahungu'},
  'age_6_11': {'en': '6–11 mo', 'rw': 'Amezi 6–11'},
  'age_12_23': {'en': '12–23 mo', 'rw': 'Amezi 12–23'},
  'age_24_59': {'en': '24–59 mo', 'rw': 'Amezi 24–59'},
  'of_screened': {'en': 'of screened', 'rw': 'by\'abasuzumwe'},
  'of_referred': {'en': 'of referred', 'rw': 'by\'aboherejwe'},
  'no_data': {'en': 'No data for this period yet.', 'rw': 'Nta makuru arahari muri iki gihe.'},
  'sup_title': {'en': 'Supervisor dashboard', 'rw': 'Imbonerahamwe y\'umugenzuzi'},
  'sup_enter': {'en': 'Enter the supervisor PIN', 'rw': 'Andika umubare w\'ibanga w\'umugenzuzi'},
  'sup_ppv': {'en': 'Confirmed by blood test', 'rw': 'Byemejwe n\'ikizamini cy\'amaraso'},
  'sup_ppv_note': {
    'en': 'Share of tested referrals with Hb below 11 g/dL. Children who were not referred are not tested, so missed cases cannot be counted here.',
    'rw': 'Igipimo cy\'aboherejwe bapimwe bafite Hb iri munsi ya 11 g/dL. Abatoherejwe ntibapimwa, bityo abatabonetse ntibashobora kubarwa hano.'
  },
  'tested_n': {'en': '{n} tested', 'rw': '{n} bapimwe'},
  'mean_hb': {'en': 'Mean Hb (tested)', 'rw': 'Hb igereranyo (abapimwe)'},
  'retake_rate': {'en': 'Photo retakes', 'rw': 'Amafoto yongeye gufatwa'},
  'retake_note': {'en': 'High values mean photo technique needs practice.', 'rw': 'Umubare munini usobanura ko gufata ifoto bikeneye imyitozo.'},
  'export_csv': {'en': 'Export CSV', 'rw': 'Sohora CSV'},
  'export_pdf': {'en': 'Export PDF report', 'rw': 'Sohora raporo ya PDF'},
  'export_note': {
    'en': 'Exports contain no names and no photos. You choose where to send them.',
    'rw': 'Ibisohorwa nta mazina cyangwa amafoto birimo. Ni wowe uhitamo aho ubyohereza.'
  },
  'model_in_use': {'en': 'Model in use', 'rw': 'Porogaramu ikoreshwa'},
  'kpis': {'en': 'Key numbers', 'rw': 'Imibare y\'ingenzi'},
  'quality': {'en': 'Photo quality', 'rw': 'Ubwiza bw\'amafoto'},
  'equity': {'en': 'Who is screened', 'rw': 'Abasuzumwa'},

  // ---- settings / about
  'settings_title': {'en': 'Settings', 'rw': 'Igenamiterere'},
  'language': {'en': 'Language', 'rw': 'Ururimi'},
  'work_area': {'en': 'Work area', 'rw': 'Aho ukorera'},
  'change_pin': {'en': 'Change my PIN', 'rw': 'Hindura umubare w\'ibanga'},
  'change_sup_pin': {'en': 'Change supervisor PIN', 'rw': 'Hindura umubare w\'umugenzuzi'},
  'supervisor_area': {'en': 'Supervisor dashboard', 'rw': 'Imbonerahamwe y\'umugenzuzi'},
  'about': {'en': 'About HemoSight', 'rw': 'Ibyerekeye HemoSight'},
  'delete_all': {'en': 'Delete all data', 'rw': 'Siba amakuru yose'},
  'delete_all_body': {
    'en': 'This removes every screening, follow-up and setting from this phone. It cannot be undone.',
    'rw': 'Ibi bisiba amasuzuma yose, ikurikirana n\'igenamiterere kuri iyi telefone. Ntibishobora gusubizwa.'
  },
  'delete_confirm': {'en': 'Delete everything', 'rw': 'Siba byose'},
  'enter_current_pin': {'en': 'Enter your current PIN', 'rw': 'Andika umubare w\'ibanga usanzwe'},
  'pin_changed': {'en': 'PIN changed.', 'rw': 'Umubare w\'ibanga wahinduwe.'},
  'privacy': {'en': 'Privacy', 'rw': 'Ibanga'},
  'privacy_body': {
    'en': 'No names, no photos, no internet. Records stay on this phone until you delete them.',
    'rw': 'Nta mazina, nta mafoto, nta interineti. Amakuru aguma kuri iyi telefone kugeza uyasibye.'
  },
  'about_what': {'en': 'What it does', 'rw': 'Icyo ikora'},
  'about_what_body': {
    'en': 'HemoSight estimates from one eyelid photo whether a child aged 6–59 months may be anemic (Hb below 11 g/dL) and should get a blood test.',
    'rw': 'HemoSight ireba ku ifoto imwe y\'igihenehene niba umwana w\'amezi 6–59 ashobora kuba afite amaraso make (Hb iri munsi ya 11 g/dL) akwiye gupimwa amaraso.'
  },
  'about_data': {'en': 'Trained on', 'rw': 'Yigishijwe kuri'},
  'about_accuracy': {'en': 'Measured accuracy', 'rw': 'Ubunyangamugayo bwapimwe'},
  'about_limits': {'en': 'Limits', 'rw': 'Imbibi'},
  'about_limits_body': {
    'en': 'Trained on children from Ghana; not yet tested on Rwandan children. Phone photos in poor light are less reliable. It does not replace a blood test.',
    'rw': 'Yigishijwe ku bana bo muri Ghana; ntirageragezwa ku bana bo mu Rwanda. Amafoto afashwe nabi mu rumuri ruke ntiyizewe cyane. Ntisimbura ikizamini cy\'amaraso.'
  },
  'about_team': {'en': 'Team', 'rw': 'Itsinda'},
  'recall': {'en': 'Anemic children caught (recall)', 'rw': 'Abana bafite amaraso make babonetse'},
  'specificity': {'en': 'Healthy children not referred', 'rw': 'Abazima batoherejwe'},
  'version': {'en': 'Version', 'rw': 'Verisiyo'},
};
