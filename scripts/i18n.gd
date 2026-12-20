class_name I18n
extends RefCounted
## ترجمة الواجهة: النص الأصلي بالعربية. ما لا يوجد له ترجمة يبقى بالعربية.

const LANGS := {"ar": "العربية", "en": "English", "fr": "Français"}

const T := [
	["إلغاء", "Cancel", "Annuler"], ["تم", "Done", "Terminé"], ["حفظ", "Save", "Enregistrer"], ["حذف", "Delete", "Supprimer"],
	["إرسال", "Send", "Envoyer"], ["إغلاق", "Close", "Fermer"], ["بحث", "Search", "Rechercher"], ["مفعّل", "On", "Activé"], ["معطّل", "Off", "Désactivé"],
	["الإعدادات", "Settings", "Paramètres"], ["المحادثات", "Chats", "Discussions"], ["القنوات", "Channels", "Chaînes"], ["المجموعات", "Groups", "Groupes"],
	["المجتمعات", "Communities", "Communautés"], ["الحساب", "Account", "Compte"], ["الدردشات", "Chats", "Discussions"], ["الشكل", "Appearance", "Apparence"],
	["الإشعارات", "Notifications", "Notifications"], ["التخزين والبيانات", "Storage and data", "Stockage et données"], ["لغة التطبيق", "App language", "Langue de l'application"],
	["الملف الشخصي", "Profile", "Profil"], ["الاسم، النبذة، الصورة", "Name, bio, photo", "Nom, bio, photo"], ["البريد، رمز الاسترداد، تسجيل الخروج", "Email, recovery code, log out", "E-mail, code de récupération, déconnexion"],
	["خلفية المحادثات", "Chat wallpaper", "Fond des discussions"], ["الثيم والألوان", "Theme and colors", "Thème et couleurs"], ["الصوت والاهتزاز", "Sound and vibration", "Son et vibration"],
	["مسح الذاكرة المؤقتة", "Clear cache", "Vider le cache"], ["بوتاتي", "My bots", "Mes bots"], ["إنشاء وإدارة البوتات", "Create and manage bots", "Créer et gérer des bots"],
	["لوحة المطوّر", "Developer panel", "Panneau développeur"], ["المساعدة والتحديث", "Help and updates", "Aide et mises à jour"], ["ابحث في الإعدادات", "Search settings", "Rechercher dans les paramètres"],
	["تسجيل الخروج", "Log out", "Se déconnecter"], ["تسجيل الدخول", "Log in", "Connexion"], ["دخول", "Enter", "Entrer"], ["إنشاء حساب جديد", "Create new account", "Créer un compte"],
	["أنشئ حسابي", "Create my account", "Créer mon compte"], ["اسم المستخدم", "Username", "Nom d'utilisateur"], ["كلمة المرور", "Password", "Mot de passe"],
	["نسيت كلمة المرور؟", "Forgot password?", "Mot de passe oublié ?"], ["تواصل بلا حدود", "Connect without limits", "Communiquez sans limites"],
	["البريد الإلكتروني", "Email", "E-mail"], ["رمز استرداد الحساب", "Account recovery code", "Code de récupération"], ["استعادة الحساب", "Recover account", "Récupérer le compte"],
	["عندي رمز استرداد", "I have a recovery code", "J'ai un code de récupération"], ["طلب استعادة من المطوّر", "Ask the developer to recover", "Demander au développeur"],
	["رمز عبر البريد", "Code by email", "Code par e-mail"], ["إرسال الرمز", "Send code", "Envoyer le code"], ["تأكيد", "Confirm", "Confirmer"], ["حفظته", "I saved it", "Je l'ai enregistré"],
	["تغيير كلمة المرور", "Change password", "Changer le mot de passe"], ["كلمة المرور الجديدة", "New password", "Nouveau mot de passe"],
	["خلفية من المعرض", "Wallpaper from gallery", "Fond depuis la galerie"], ["إزالة الخلفية المخصصة", "Remove custom wallpaper", "Supprimer le fond"],
	["اختر الثيم", "Choose theme", "Choisir le thème"], ["حفظ التغييرات", "Save changes", "Enregistrer les modifications"], ["اسمك", "Your name", "Votre nom"],
	["نبذة عنك (اختياري)", "About you (optional)", "À propos (facultatif)"], ["محادثة جديدة", "New chat", "Nouvelle discussion"], ["مجموعة جديدة", "New group", "Nouveau groupe"],
	["قناة جديدة", "New channel", "Nouvelle chaîne"], ["الانضمام بكود دعوة", "Join with invite code", "Rejoindre avec un code"], ["ابحث في المحادثات", "Search chats", "Rechercher des discussions"],
	["ابحث في القنوات", "Search channels", "Rechercher des chaînes"], ["الكل", "All", "Tous"], ["غير المقروءة", "Unread", "Non lus"], ["اكتب رسالة", "Type a message", "Écrire un message"],
	["رابط الدعوة", "Invite link", "Lien d'invitation"], ["إضافة أعضاء", "Add members", "Ajouter des membres"], ["أدوات المطوّر", "Developer tools", "Outils développeur"],
	["مغادرة", "Leave", "Quitter"], ["حذف نهائياً", "Delete permanently", "Supprimer définitivement"], ["مالك", "Owner", "Propriétaire"], ["مشرف", "Admin", "Admin"],
	["قناة", "Channel", "Chaîne"], ["مجموعة", "Group", "Groupe"], ["صورة", "Photo", "Photo"], ["📷 صورة", "📷 Photo", "📷 Photo"], ["🙂 ملصق", "🙂 Sticker", "🙂 Autocollant"],
	["🎤 رسالة صوتية", "🎤 Voice message", "🎤 Message vocal"], ["أمس", "Yesterday", "Hier"], ["تعذر الاتصال بالإنترنت", "No internet connection", "Pas de connexion Internet"],
	["تعذر التنفيذ", "Action failed", "Échec de l'action"], ["حدث خطأ، حاول مرة أخرى", "Something went wrong, try again", "Une erreur est survenue, réessayez"],
	["انتهت المكالمة", "Call ended", "Appel terminé"], ["مكالمة واردة…", "Incoming call…", "Appel entrant…"], ["جارٍ الاتصال…", "Calling…", "Appel en cours…"],
	["تحديث الآن", "Update now", "Mettre à jour"], ["لاحقاً", "Later", "Plus tard"], ["إعادة التشغيل", "Restart", "Redémarrer"], ["التحقق من وجود تحديث الآن", "Check for updates now", "Rechercher des mises à jour"],
	["جارٍ التحقق…", "Checking…", "Vérification…"], ["اكتمل التحقق", "Check complete", "Vérification terminée"], ["جارٍ التحميل…", "Loading…", "Chargement…"],
	["صوت الإشعارات: ", "Notification sound: ", "Son des notifications : "], ["الاهتزاز: ", "Vibration: ", "Vibration : "], ["الحالات", "Status", "Statuts"],
	["تم النسخ", "Copied", "Copié"], ["إنشاء", "Create", "Créer"], ["انضمام", "Join", "Rejoindre"], ["تعديل الاسم والوصف", "Edit name and description", "Modifier le nom et la description"],
	["رسائل ذاتية الاختفاء", "Disappearing messages", "Messages éphémères"], ["إبلاغ عن المستخدم", "Report user", "Signaler l'utilisateur"], ["حظر / إلغاء حظر المستخدم", "Block / unblock user", "Bloquer / débloquer"],
	["أزرق المحيط", "Ocean blue", "Bleu océan"], ["بنفسجي", "Purple", "Violet"], ["زمردي", "Emerald", "Émeraude"], ["غروب", "Sunset", "Coucher de soleil"], ["أسود AMOLED", "AMOLED black", "Noir AMOLED"],
]

static var _maps := {}

static func lang() -> String:
	return str(UI.pref("lang", "ar"))

static func t(s: String) -> String:
	var l := lang()
	if l == "ar" or s == "":
		return s
	if _maps.is_empty():
		for row in T:
			_maps[row[0]] = {"en": row[1], "fr": row[2]}
	var m = _maps.get(s)
	return str(m[l]) if m != null else s
