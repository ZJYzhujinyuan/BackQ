#!/usr/bin/env python3
"""BackQ localization generator.

Single source of truth for all UI strings in 16 languages. Emits:
  BackQ/Localization/Localizable.xcstrings
  BackQ/Localization/InfoPlist.xcstrings
Audits full key x language coverage before writing. Re-run after editing strings.
"""
import json
import os
import sys

LANGS = ["en", "zh-Hans", "zh-Hant", "ja", "ko", "fr", "de", "es",
         "pt-BR", "it", "ru", "ar", "th", "vi", "id", "tr"]

T = {
    "app.title": {
        "en": "BackQ", "zh-Hans": "还我快捷键", "zh-Hant": "還我快捷鍵",
        "ja": "BackQ", "ko": "BackQ", "fr": "BackQ", "de": "BackQ", "es": "BackQ",
        "pt-BR": "BackQ", "it": "BackQ", "ru": "BackQ", "ar": "BackQ",
        "th": "BackQ", "vi": "BackQ", "id": "BackQ", "tr": "BackQ",
    },
    "app.tagline": {
        "en": "Take ⌘Q back — one press quits.",
        "zh-Hans": "把 ⌘Q 还给用户，按一下立即退出",
        "zh-Hant": "把 ⌘Q 還給使用者，按一下立即結束",
        "ja": "⌘Q を取り戻そう。ワンプッシュで終了",
        "ko": "⌘Q를 되찾으세요. 한 번 누르면 바로 종료",
        "fr": "Récupérez ⌘Q — une pression quitte.",
        "de": "Hol dir ⌘Q zurück – ein Druck beendet.",
        "es": "Recupera ⌘Q: una pulsación y sale.",
        "pt-BR": "Recupere o ⌘Q — um toque encerra.",
        "it": "Riprenditi ⌘Q: una pressione ed esci.",
        "ru": "Верните ⌘Q — одно нажатие и выход.",
        "ar": "استعد ⌘Q — ضغطة واحدة للإنهاء.",
        "th": "คืน ⌘Q ให้คุณ กดครั้งเดียวออกทันที",
        "vi": "Lấy lại ⌘Q — nhấn một lần là thoát.",
        "id": "Rebut ⌘Q — sekali tekan langsung keluar.",
        "tr": "⌘Q'yu geri alın — tek basışta çıkar.",
    },
    "status.active": {
        "en": "Active", "zh-Hans": "接管中", "zh-Hant": "接管中",
        "ja": "有効", "ko": "활성화됨", "fr": "Actif", "de": "Aktiv", "es": "Activo",
        "pt-BR": "Ativo", "it": "Attivo", "ru": "Активно", "ar": "نشط",
        "th": "ทำงานอยู่", "vi": "Đang bật", "id": "Aktif", "tr": "Etkin",
    },
    "status.paused": {
        "en": "Paused", "zh-Hans": "已暂停", "zh-Hant": "已暫停",
        "ja": "一時停止中", "ko": "일시 중지됨", "fr": "En pause", "de": "Pausiert", "es": "En pausa",
        "pt-BR": "Pausado", "it": "In pausa", "ru": "Пауза", "ar": "متوقف مؤقتًا",
        "th": "หยุดชั่วคราว", "vi": "Tạm dừng", "id": "Dijeda", "tr": "Duraklatıldı",
    },
    "status.needsPermission": {
        "en": "Permission needed", "zh-Hans": "待授权", "zh-Hant": "待授權",
        "ja": "権限が必要", "ko": "권한 필요", "fr": "Autorisation requise", "de": "Berechtigung nötig",
        "es": "Permiso necesario", "pt-BR": "Permissão necessária", "it": "Permesso necessario",
        "ru": "Нужно разрешение", "ar": "يلزم الإذن", "th": "ต้องได้รับอนุญาต",
        "vi": "Cần cấp quyền", "id": "Perlu izin", "tr": "İzin gerekli",
    },
    "action.enable": {
        "en": "Enable", "zh-Hans": "开启接管", "zh-Hant": "開啟接管",
        "ja": "有効にする", "ko": "켜기", "fr": "Activer", "de": "Aktivieren", "es": "Activar",
        "pt-BR": "Ativar", "it": "Attiva", "ru": "Включить", "ar": "تفعيل",
        "th": "เปิดการดักจับ", "vi": "Bật", "id": "Aktifkan", "tr": "Etkinleştir",
    },
    "action.pause": {
        "en": "Pause", "zh-Hans": "暂停接管", "zh-Hant": "暫停接管",
        "ja": "一時停止", "ko": "일시 중지", "fr": "Suspendre", "de": "Pausieren", "es": "Pausar",
        "pt-BR": "Pausar", "it": "Pausa", "ru": "Приостановить", "ar": "إيقاف مؤقت",
        "th": "หยุดการดักจับ", "vi": "Tạm dừng", "id": "Jeda", "tr": "Duraklat",
    },
    "status.closeHint": {
        "en": "Closing the window only hides it — interception keeps running. Quit fully with ⌘Q or Dock → Quit.",
        "zh-Hans": "关闭窗口仅隐藏，接管在后台继续；完全退出请用 ⌘Q 或 Dock 右键退出",
        "zh-Hant": "關閉視窗僅隱藏，接管在背景繼續；完全結束請用 ⌘Q 或 Dock 右鍵結束",
        "ja": "ウィンドウを閉じても非表示になるだけで、介入はバックグラウンドで継続します。完全終了は ⌘Q または Dock の右クリック→終了",
        "ko": "창을 닫아도 숨겨질 뿐 가로채기는 백그라운드에서 계속됩니다. 완전 종료는 ⌘Q 또는 Dock 우클릭→종료",
        "fr": "Fermer la fenêtre ne fait que la masquer — l'interception continue en arrière-plan. Quittez avec ⌘Q ou Dock → Quitter.",
        "de": "Das Schließen des Fensters blendet es nur aus – das Abfangen läuft im Hintergrund weiter. Vollständig beenden mit ⌘Q oder Dock → Beenden.",
        "es": "Cerrar la ventana solo la oculta; la intercepción sigue en segundo plano. Sal del todo con ⌘Q o Dock → Salir.",
        "pt-BR": "Fechar a janela apenas a oculta — a interceptação continua em segundo plano. Encerre de vez com ⌘Q ou Dock → Encerrar.",
        "it": "Chiudere la finestra la nasconde soltanto: l'intercettazione continua in background. Esci del tutto con ⌘Q o Dock → Esci.",
        "ru": "Закрытие окна лишь скрывает его — перехват продолжается в фоне. Полный выход: ⌘Q или Dock → Завершить.",
        "ar": "إغلاق النافذة يخفيها فقط — يستمر الاعتراض في الخلفية. للإنهاء الكامل استخدم ⌘Q أو Dock → إنهاء.",
        "th": "ปิดหน้าต่างเป็นเพียงการซ่อน การดักจับยังทำงานเบื้องหลัง ออกถาวรด้วย ⌘Q หรือคลิกขวาที่ Dock → ออก",
        "vi": "Đóng cửa sổ chỉ ẩn đi; việc chặn phím vẫn chạy nền. Thoát hẳn bằng ⌘Q hoặc Dock → Thoát.",
        "id": "Menutup jendela hanya menyembunyikannya; intersepsi tetap berjalan di latar belakang. Keluar penuh dengan ⌘Q atau Dock → Keluar.",
        "tr": "Pencereyi kapatmak yalnızca gizler; müdahale arka planda sürer. Tamamen çıkmak için ⌘Q veya Dock → Çık.",
    },
    "permission.title": {
        "en": "Accessibility permission required", "zh-Hans": "需要辅助功能权限", "zh-Hant": "需要輔助使用權限",
        "ja": "アクセシビリティ権限が必要", "ko": "손쉬운 사용 권한 필요",
        "fr": "Autorisation d'accessibilité requise", "de": "Bedienungshilfen-Berechtigung erforderlich",
        "es": "Se requiere permiso de accesibilidad", "pt-BR": "Permissão de Acessibilidade necessária",
        "it": "Permesso di accessibilità necessario", "ru": "Требуется разрешение универсального доступа",
        "ar": "يلزم إذن تسهيلات الاستخدام", "th": "ต้องได้รับสิทธิ์การช่วยการเข้าถึง",
        "vi": "Cần quyền Trợ năng", "id": "Perlu izin Aksesibilitas", "tr": "Erişilebilirlik izni gerekli",
    },
    "permission.body": {
        "en": "BackQ intercepts ⌘Q and sends a standard quit request to the frontmost app. It recognizes only this one key combination and never records keystrokes.",
        "zh-Hans": "BackQ 拦截 ⌘Q 并代为向前台应用发送标准退出请求。仅识别这一个组合键，绝不记录任何按键内容。",
        "zh-Hant": "BackQ 攔截 ⌘Q 並代為向前景應用程式發送標準結束請求。僅辨識這一個組合鍵，絕不記錄任何按鍵內容。",
        "ja": "BackQ は ⌘Q を横取りし、前面の App に標準の終了要求を送ります。認識するのはこの組み合わせだけで、キー入力を記録することは一切ありません。",
        "ko": "BackQ는 ⌘Q를 가로채 전면 앱에 표준 종료 요청을 보냅니다. 이 조합만 인식하며 키 입력을 절대 기록하지 않습니다.",
        "fr": "BackQ intercepte ⌘Q et envoie une demande de fermeture standard à l'app au premier plan. Il ne reconnaît que cette combinaison et n'enregistre jamais les frappes.",
        "de": "BackQ fängt ⌘Q ab und sendet eine normale Beenden-Anfrage an die vorderste App. Es erkennt nur diese eine Kombination und zeichnet niemals Tastenanschläge auf.",
        "es": "BackQ intercepta ⌘Q y envía una solicitud de salida estándar a la app en primer plano. Solo reconoce esta combinación y nunca registra pulsaciones.",
        "pt-BR": "O BackQ intercepta ⌘Q e envia um pedido de encerramento padrão ao app em primeiro plano. Reconhece apenas essa combinação e nunca registra teclas.",
        "it": "BackQ intercetta ⌘Q e invia una richiesta di uscita standard all'app in primo piano. Riconosce solo questa combinazione e non registra mai i tasti.",
        "ru": "BackQ перехватывает ⌘Q и отправляет стандартный запрос на выход активному приложению. Распознаётся только эта комбинация; нажатия клавиш не записываются.",
        "ar": "يعترض BackQ ⌘Q ويرسل طلب إنهاء قياسيًا للتطبيق الأمامي. يتعرف على هذه المجموعة فقط ولا يسجل ضغطات المفاتيح أبدًا.",
        "th": "BackQ ดักจับ ⌘Q แล้วส่งคำขอออกตามมาตรฐานไปยังแอปที่อยู่ด้านหน้า รู้จักเพียงคีย์ลัดนี้เท่านั้นและไม่บันทึกการกดแป้นพิมพ์ใด ๆ",
        "vi": "BackQ chặn ⌘Q và gửi yêu cầu thoát tiêu chuẩn đến ứng dụng đang ở phía trước. Chỉ nhận diện tổ hợp này và không bao giờ ghi lại phím bấm.",
        "id": "BackQ mencegat ⌘Q dan mengirim permintaan keluar standar ke app terdepan. Hanya kombinasi ini yang dikenali dan ketikan tidak pernah direkam.",
        "tr": "BackQ ⌘Q'yu yakalar ve öndeki uygulamaya standart çıkış isteği gönderir. Yalnızca bu kombinasyonu tanır ve tuş vuruşlarını asla kaydetmez.",
    },
    "permission.openSettings": {
        "en": "Open System Settings", "zh-Hans": "打开系统设置", "zh-Hant": "打開系統設定",
        "ja": "システム設定を開く", "ko": "시스템 설정 열기", "fr": "Ouvrir Réglages Système",
        "de": "Systemeinstellungen öffnen", "es": "Abrir Ajustes del Sistema",
        "pt-BR": "Abrir Ajustes do Sistema", "it": "Apri Impostazioni di Sistema",
        "ru": "Открыть системные настройки", "ar": "فتح إعدادات النظام",
        "th": "เปิดการตั้งค่าระบบ", "vi": "Mở Cài đặt hệ thống",
        "id": "Buka Pengaturan Sistem", "tr": "Sistem Ayarlarını Aç",
    },
    "permission.recheck": {
        "en": "Check again", "zh-Hans": "重新检测", "zh-Hant": "重新偵測",
        "ja": "再確認", "ko": "다시 확인", "fr": "Vérifier à nouveau", "de": "Erneut prüfen",
        "es": "Comprobar de nuevo", "pt-BR": "Verificar novamente", "it": "Ricontrolla",
        "ru": "Проверить снова", "ar": "تحقق مجددًا", "th": "ตรวจสอบอีกครั้ง",
        "vi": "Kiểm tra lại", "id": "Periksa lagi", "tr": "Tekrar denetle",
    },
    "permission.granted": {
        "en": "Granted", "zh-Hans": "已授权", "zh-Hant": "已授權",
        "ja": "許可済み", "ko": "허용됨", "fr": "Accordée", "de": "Erteilt", "es": "Concedido",
        "pt-BR": "Concedida", "it": "Concesso", "ru": "Выдано", "ar": "ممنوح",
        "th": "ได้รับอนุญาตแล้ว", "vi": "Đã cấp", "id": "Diberikan", "tr": "Verildi",
    },
    "scope.title": {
        "en": "Scope", "zh-Hans": "接管范围", "zh-Hant": "接管範圍",
        "ja": "対象範囲", "ko": "적용 범위", "fr": "Portée", "de": "Umfang", "es": "Ámbito",
        "pt-BR": "Escopo", "it": "Ambito", "ru": "Область действия", "ar": "النطاق",
        "th": "ขอบเขต", "vi": "Phạm vi", "id": "Cakupan", "tr": "Kapsam",
    },
    "scope.global": {
        "en": "All apps", "zh-Hans": "全局", "zh-Hant": "全域",
        "ja": "すべての App", "ko": "모든 앱", "fr": "Toutes les apps", "de": "Alle Apps",
        "es": "Todas las apps", "pt-BR": "Todos os apps", "it": "Tutte le app",
        "ru": "Все приложения", "ar": "كل التطبيقات", "th": "ทุกแอป",
        "vi": "Tất cả ứng dụng", "id": "Semua app", "tr": "Tüm uygulamalar",
    },
    "scope.list": {
        "en": "Listed apps", "zh-Hans": "仅名单", "zh-Hant": "僅名單",
        "ja": "リストのみ", "ko": "목록만", "fr": "Apps listées", "de": "Nur Liste",
        "es": "Solo lista", "pt-BR": "Só lista", "it": "Solo elenco",
        "ru": "Только список", "ar": "القائمة فقط", "th": "เฉพาะรายการ",
        "vi": "Chỉ danh sách", "id": "Hanya daftar", "tr": "Yalnızca liste",
    },
    "scope.global.hint": {
        "en": "Applies to every frontmost app except protected ones.",
        "zh-Hans": "对所有前台应用生效（保护名单除外）",
        "zh-Hant": "對所有前景應用程式生效（保護名單除外）",
        "ja": "保護対象を除く、前面のすべての App に適用されます",
        "ko": "보호 목록을 제외한 모든 전면 앱에 적용됩니다",
        "fr": "S'applique à toutes les apps au premier plan, sauf celles protégées.",
        "de": "Gilt für jede vorderste App außer den geschützten.",
        "es": "Se aplica a todas las apps en primer plano salvo las protegidas.",
        "pt-BR": "Aplica-se a todos os apps em primeiro plano, exceto os protegidos.",
        "it": "Si applica a tutte le app in primo piano tranne quelle protette.",
        "ru": "Действует для всех активных приложений, кроме защищённых.",
        "ar": "ينطبق على كل تطبيق أمامي باستثناء المحمية.",
        "th": "ใช้กับทุกแอปที่อยู่ด้านหน้า ยกเว้นแอปที่ได้รับการป้องกัน",
        "vi": "Áp dụng cho mọi ứng dụng ở phía trước, trừ các ứng dụng được bảo vệ.",
        "id": "Berlaku untuk semua app terdepan kecuali yang dilindungi.",
        "tr": "Korumalı olanlar hariç öndeki tüm uygulamalara uygulanır.",
    },
    "scope.list.hint": {
        "en": "Applies only to apps in the list.",
        "zh-Hans": "仅对名单内应用生效",
        "zh-Hant": "僅對名單內應用程式生效",
        "ja": "リスト内の App にのみ適用されます",
        "ko": "목록에 있는 앱에만 적용됩니다",
        "fr": "S'applique uniquement aux apps de la liste.",
        "de": "Gilt nur für Apps in der Liste.",
        "es": "Solo se aplica a las apps de la lista.",
        "pt-BR": "Aplica-se apenas aos apps da lista.",
        "it": "Si applica solo alle app nell'elenco.",
        "ru": "Действует только для приложений из списка.",
        "ar": "ينطبق فقط على التطبيقات في القائمة.",
        "th": "ใช้กับแอปในรายการเท่านั้น",
        "vi": "Chỉ áp dụng cho ứng dụng trong danh sách.",
        "id": "Hanya berlaku untuk app dalam daftar.",
        "tr": "Yalnızca listedeki uygulamalara uygulanır.",
    },
    "list.excluded": {
        "en": "Excluded apps", "zh-Hans": "排除应用", "zh-Hant": "排除應用程式",
        "ja": "除外 App", "ko": "제외 앱", "fr": "Apps exclues", "de": "Ausgeschlossene Apps",
        "es": "Apps excluidas", "pt-BR": "Apps excluídos", "it": "App escluse",
        "ru": "Исключённые приложения", "ar": "التطبيقات المستثناة", "th": "แอปที่ยกเว้น",
        "vi": "Ứng dụng loại trừ", "id": "App yang dikecualikan", "tr": "Hariç tutulan uygulamalar",
    },
    "list.included": {
        "en": "Managed apps", "zh-Hans": "接管名单", "zh-Hant": "接管名單",
        "ja": "対象 App", "ko": "관리 앱", "fr": "Apps gérées", "de": "Verwaltete Apps",
        "es": "Apps gestionadas", "pt-BR": "Apps gerenciados", "it": "App gestite",
        "ru": "Управляемые приложения", "ar": "التطبيقات المُدارة", "th": "แอปที่จัดการ",
        "vi": "Ứng dụng được quản lý", "id": "App yang dikelola", "tr": "Yönetilen uygulamalar",
    },
    "list.add": {
        "en": "Add app", "zh-Hans": "添加应用", "zh-Hant": "新增應用程式",
        "ja": "App を追加", "ko": "앱 추가", "fr": "Ajouter une app", "de": "App hinzufügen",
        "es": "Añadir app", "pt-BR": "Adicionar app", "it": "Aggiungi app",
        "ru": "Добавить приложение", "ar": "إضافة تطبيق", "th": "เพิ่มแอป",
        "vi": "Thêm ứng dụng", "id": "Tambah app", "tr": "Uygulama ekle",
    },
    "list.empty": {
        "en": "No apps yet. Use “Add app”.",
        "zh-Hans": "暂无应用，点击“添加应用”",
        "zh-Hant": "尚無應用程式，點擊「新增應用程式」",
        "ja": "App がありません。「App を追加」から追加してください",
        "ko": "앱이 없습니다. “앱 추가”를 사용하세요",
        "fr": "Aucune app. Utilisez « Ajouter une app ».",
        "de": "Keine Apps. „App hinzufügen“ verwenden.",
        "es": "Sin apps. Usa «Añadir app».",
        "pt-BR": "Nenhum app. Use “Adicionar app”.",
        "it": "Nessuna app. Usa “Aggiungi app”.",
        "ru": "Пока пусто. Нажмите «Добавить приложение».",
        "ar": "لا تطبيقات بعد. استخدم «إضافة تطبيق».",
        "th": "ยังไม่มีแอป ใช้ “เพิ่มแอป”",
        "vi": "Chưa có ứng dụng. Hãy dùng “Thêm ứng dụng”.",
        "id": "Belum ada app. Gunakan “Tambah app”.",
        "tr": "Henüz uygulama yok. “Uygulama ekle”yi kullanın.",
    },
    "list.running": {
        "en": "Running apps", "zh-Hans": "运行中的应用", "zh-Hant": "執行中的應用程式",
        "ja": "実行中の App", "ko": "실행 중인 앱", "fr": "Apps ouvertes", "de": "Laufende Apps",
        "es": "Apps en ejecución", "pt-BR": "Apps em execução", "it": "App in esecuzione",
        "ru": "Запущенные приложения", "ar": "التطبيقات قيد التشغيل", "th": "แอปที่กำลังทำงาน",
        "vi": "Ứng dụng đang chạy", "id": "App yang berjalan", "tr": "Çalışan uygulamalar",
    },
    "list.remove": {
        "en": "Remove", "zh-Hans": "移除", "zh-Hant": "移除",
        "ja": "削除", "ko": "제거", "fr": "Retirer", "de": "Entfernen", "es": "Quitar",
        "pt-BR": "Remover", "it": "Rimuovi", "ru": "Убрать", "ar": "إزالة",
        "th": "นำออก", "vi": "Xóa", "id": "Hapus", "tr": "Kaldır",
    },
    "session.title": {
        "en": "This session", "zh-Hans": "本次会话", "zh-Hant": "本次工作階段",
        "ja": "このセッション", "ko": "이번 세션", "fr": "Cette session", "de": "Diese Sitzung",
        "es": "Esta sesión", "pt-BR": "Esta sessão", "it": "Questa sessione",
        "ru": "Текущий сеанс", "ar": "هذه الجلسة", "th": "เซสชันนี้",
        "vi": "Phiên này", "id": "Sesi ini", "tr": "Bu oturum",
    },
    "session.count": {
        "en": "%@ takeovers", "zh-Hans": "已接管 %@ 次", "zh-Hant": "已接管 %@ 次",
        "ja": "介入 %@ 回", "ko": "가로챔 %@회", "fr": "%@ interceptions", "de": "%@ Abfänge",
        "es": "%@ intercepciones", "pt-BR": "%@ interceptações", "it": "%@ intercettazioni",
        "ru": "Перехватов: %@", "ar": "عمليات الاعتراض: %@", "th": "ดักจับ %@ ครั้ง",
        "vi": "Đã chặn %@ lần", "id": "%@ intersepsi", "tr": "%@ müdahale",
    },
    "log.title": {
        "en": "Recent", "zh-Hans": "最近记录", "zh-Hant": "最近紀錄",
        "ja": "最近の履歴", "ko": "최근 기록", "fr": "Récents", "de": "Verlauf",
        "es": "Recientes", "pt-BR": "Recentes", "it": "Recenti",
        "ru": "Недавние", "ar": "الأخير", "th": "ล่าสุด",
        "vi": "Gần đây", "id": "Terbaru", "tr": "Son",
    },
    "log.empty": {
        "en": "No events yet", "zh-Hans": "暂无记录", "zh-Hant": "尚無紀錄",
        "ja": "まだ履歴はありません", "ko": "아직 기록 없음", "fr": "Aucun événement",
        "de": "Noch keine Ereignisse", "es": "Sin eventos", "pt-BR": "Nenhum evento",
        "it": "Nessun evento", "ru": "Пока нет событий", "ar": "لا أحداث بعد",
        "th": "ยังไม่มีเหตุการณ์", "vi": "Chưa có sự kiện", "id": "Belum ada peristiwa",
        "tr": "Henüz olay yok",
    },
    "log.quit": {
        "en": "Quit", "zh-Hans": "已退出", "zh-Hant": "已結束",
        "ja": "終了", "ko": "종료됨", "fr": "Quittée", "de": "Beendet", "es": "Cerrada",
        "pt-BR": "Encerrado", "it": "Uscita", "ru": "Завершено", "ar": "تم الإنهاء",
        "th": "ออกแล้ว", "vi": "Đã thoát", "id": "Keluar", "tr": "Çıkıldı",
    },
    "log.failed": {
        "en": "Failed", "zh-Hans": "退出失败", "zh-Hant": "結束失敗",
        "ja": "失敗", "ko": "실패", "fr": "Échec", "de": "Fehlgeschlagen", "es": "Falló",
        "pt-BR": "Falhou", "it": "Non riuscito", "ru": "Сбой", "ar": "فشل",
        "th": "ล้มเหลว", "vi": "Thất bại", "id": "Gagal", "tr": "Başarısız",
    },
    "settings.title": {
        "en": "Settings", "zh-Hans": "设置", "zh-Hant": "設定",
        "ja": "設定", "ko": "설정", "fr": "Réglages", "de": "Einstellungen", "es": "Ajustes",
        "pt-BR": "Ajustes", "it": "Impostazioni", "ru": "Настройки", "ar": "الإعدادات",
        "th": "การตั้งค่า", "vi": "Cài đặt", "id": "Pengaturan", "tr": "Ayarlar",
    },
    "settings.launchAtLogin": {
        "en": "Launch at login", "zh-Hans": "开机自启", "zh-Hant": "開機時啟動",
        "ja": "ログイン時に起動", "ko": "로그인 시 실행", "fr": "Lancer à la connexion",
        "de": "Beim Anmelden starten", "es": "Iniciar al iniciar sesión",
        "pt-BR": "Iniciar no login", "it": "Avvia al login", "ru": "Запускать при входе",
        "ar": "التشغيل عند تسجيل الدخول", "th": "เปิดเมื่อเข้าสู่ระบบ",
        "vi": "Khởi chạy khi đăng nhập", "id": "Jalankan saat login", "tr": "Girişte başlat",
    },
    "settings.launchHint": {
        "en": "Off by default. Entirely your choice.",
        "zh-Hans": "默认关闭，完全由你决定",
        "zh-Hant": "預設關閉，完全由你決定",
        "ja": "デフォルトはオフ。完全にあなたの選択です",
        "ko": "기본값은 꺼짐. 전적으로 사용자의 선택입니다",
        "fr": "Désactivé par défaut. Entièrement votre choix.",
        "de": "Standardmäßig aus. Ganz Ihre Entscheidung.",
        "es": "Desactivado por defecto. Tú decides.",
        "pt-BR": "Desativado por padrão. A escolha é sua.",
        "it": "Disattivato di default. Scelta tua.",
        "ru": "По умолчанию выключено. Решаете вы.",
        "ar": "متوقف افتراضيًا. القرار لك بالكامل.",
        "th": "ค่าเริ่มต้นคือปิด คุณเลือกเองทั้งหมด",
        "vi": "Mặc định tắt. Hoàn toàn do bạn chọn.",
        "id": "Nonaktif secara default. Sepenuhnya pilihan Anda.",
        "tr": "Varsayılan olarak kapalı. Tamamen sizin seçiminiz.",
    },
    "language.title": {
        "en": "Language", "zh-Hans": "语言", "zh-Hant": "語言",
        "ja": "言語", "ko": "언어", "fr": "Langue", "de": "Sprache", "es": "Idioma",
        "pt-BR": "Idioma", "it": "Lingua", "ru": "Язык", "ar": "اللغة",
        "th": "ภาษา", "vi": "Ngôn ngữ", "id": "Bahasa", "tr": "Dil",
    },
    "language.system": {
        "en": "Follow system", "zh-Hans": "跟随系统", "zh-Hant": "跟隨系統",
        "ja": "システムに従う", "ko": "시스템 따르기", "fr": "Suivre le système",
        "de": "System folgen", "es": "Seguir el sistema", "pt-BR": "Seguir o sistema",
        "it": "Segui il sistema", "ru": "Как в системе", "ar": "اتباع النظام",
        "th": "ตามระบบ", "vi": "Theo hệ thống", "id": "Ikuti sistem", "tr": "Sistemi izle",
    },
    "footer.offline": {
        "en": "Fully offline · No uploads · MIT open source",
        "zh-Hans": "完全离线 · 无上传 · MIT 开源",
        "zh-Hant": "完全離線 · 無上傳 · MIT 開源",
        "ja": "完全オフライン · アップロードなし · MIT オープンソース",
        "ko": "완전 오프라인 · 업로드 없음 · MIT 오픈 소스",
        "fr": "Entièrement hors ligne · Aucun envoi · Open source MIT",
        "de": "Vollständig offline · Keine Uploads · MIT-Open-Source",
        "es": "Totalmente sin conexión · Sin subidas · Código abierto MIT",
        "pt-BR": "Totalmente offline · Sem uploads · Código aberto MIT",
        "it": "Completamente offline · Nessun upload · Open source MIT",
        "ru": "Полностью офлайн · Без загрузок · Открытый код MIT",
        "ar": "غير متصل تمامًا · بلا رفع · مفتوح المصدر MIT",
        "th": "ออฟไลน์ทั้งหมด · ไม่มีการอัปโหลด · โอเพนซอร์ส MIT",
        "vi": "Hoàn toàn ngoại tuyến · Không tải lên · Mã nguồn mở MIT",
        "id": "Sepenuhnya offline · Tanpa unggahan · Sumber terbuka MIT",
        "tr": "Tamamen çevrimdışı · Yükleme yok · MIT açık kaynak",
    },
    "footer.version": {
        "en": "Version %@", "zh-Hans": "版本 %@", "zh-Hant": "版本 %@",
        "ja": "バージョン %@", "ko": "버전 %@", "fr": "Version %@", "de": "Version %@",
        "es": "Versión %@", "pt-BR": "Versão %@", "it": "Versione %@",
        "ru": "Версия %@", "ar": "الإصدار %@", "th": "เวอร์ชัน %@",
        "vi": "Phiên bản %@", "id": "Versi %@", "tr": "Sürüm %@",
    },
    "protected.note": {
        "en": "BackQ itself and system processes are never intercepted.",
        "zh-Hans": "自身与系统进程永不接管",
        "zh-Hant": "自身與系統程序永不接管",
        "ja": "BackQ 自身とシステムプロセスは介入対象になりません",
        "ko": "BackQ 자체와 시스템 프로세스는 가로채지 않습니다",
        "fr": "BackQ lui-même et les processus système ne sont jamais interceptés.",
        "de": "BackQ selbst und Systemprozesse werden nie abgefangen.",
        "es": "BackQ y los procesos del sistema nunca se interceptan.",
        "pt-BR": "O próprio BackQ e processos do sistema nunca são interceptados.",
        "it": "BackQ stesso e i processi di sistema non vengono mai intercettati.",
        "ru": "Сам BackQ и системные процессы никогда не перехватываются.",
        "ar": "لا يتم اعتراض BackQ نفسه وعمليات النظام أبدًا.",
        "th": "จะไม่ดักจับ BackQ เองและกระบวนการระบบ",
        "vi": "Bản thân BackQ và tiến trình hệ thống không bao giờ bị chặn.",
        "id": "BackQ sendiri dan proses sistem tidak pernah dicegat.",
        "tr": "BackQ'nun kendisi ve sistem süreçleri asla yakalanmaz.",
    },
}


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def catalog(strings):
    return {
        "sourceLanguage": "en",
        "strings": {
            key: {
                "extractionState": "manual",
                "localizations": {lang: unit(value) for lang, value in data.items()},
            }
            for key, data in strings.items()
        },
        "version": "1.0",
    }


def main():
    problems = []
    for key, data in T.items():
        for lang in LANGS:
            if lang not in data:
                problems.append(f"missing {key} [{lang}]")
        for lang in data:
            if lang not in LANGS:
                problems.append(f"unknown lang {key} [{lang}]")
    if problems:
        print("\n".join(problems))
        sys.exit(1)

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    loc_dir = os.path.join(root, "BackQ", "Localization")
    os.makedirs(loc_dir, exist_ok=True)

    localizable = catalog(T)
    with open(os.path.join(loc_dir, "Localizable.xcstrings"), "w", encoding="utf-8") as f:
        json.dump(localizable, f, ensure_ascii=False, indent=2)
        f.write("\n")

    info = catalog({"CFBundleDisplayName": T["app.title"]})
    with open(os.path.join(loc_dir, "InfoPlist.xcstrings"), "w", encoding="utf-8") as f:
        json.dump(info, f, ensure_ascii=False, indent=2)
        f.write("\n")

    total = sum(len(d) for d in T.values())
    print(f"OK: {len(T)} keys x {len(LANGS)} languages = {total} translated units")


if __name__ == "__main__":
    main()