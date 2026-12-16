const words = {
  start: ['Start Run', 'ابدأ السباق'],
  controls: ['Controls', 'التحكم'],
  settings: ['Settings', 'الإعدادات'],
  location: ['Fayfa, Jazan', 'فيفاء، جازان'],
  country: ['Saudi Arabia', 'المملكة العربية السعودية'],
  trial: ['Time trial', 'سباق ضد الزمن'],
  km: ['km', 'كم'],
  speed: ['km/h', 'كم/س'],
  checkpoints: ['Checkpoints', 'نقاط العبور'],
  gate: ['Checkpoint', 'نقطة عبور'],
  best: ['Personal best', 'أفضل وقت'],
  resume: ['Resume', 'متابعة'],
  paused: ['Run paused', 'السباق متوقف'],
  restart: ['Restart run', 'إعادة السباق'],
  menu: ['Main menu', 'القائمة الرئيسية'],
  reset: ['Reset car', 'إعادة السيارة للمسار'],
  camera: ['Change camera', 'تغيير الكاميرا'],
  mute: ['Mute sound', 'كتم الصوت'],
  unmute: ['Enable sound', 'تشغيل الصوت'],
  pause: ['Pause', 'إيقاف مؤقت'],
  retry: ['Retry', 'حاول مجددًا'],
  gas: ['Accelerate', 'تسارع'],
  brake: ['Brake / reverse', 'فرملة / رجوع'],
  handbrake: ['Handbrake', 'فرامل اليد'],
  steer: ['Steer', 'توجيه'],
  left: ['Left', 'يسار'],
  right: ['Right', 'يمين'],
  layout: ['Steering side', 'جهة التوجيه'],
  sensitivity: ['Steering sensitivity', 'حساسية التوجيه'],
  language: ['Language', 'اللغة'],
  graphics: ['Graphics', 'الرسومات'],
  high: ['High', 'عالية'],
  medium: ['Medium', 'متوسطة'],
  low: ['Low', 'منخفضة'],
  sound: ['Sound', 'الصوت'],
  engine: ['Engine', 'المحرك'],
  effects: ['Effects', 'المؤثرات'],
  close: ['Back', 'رجوع'],
  drive: ['Ready to drive?', 'مستعد للانطلاق؟'],
  guide: [
    'Pass every gate and reach the finish as fast as you can.',
    'اعبر جميع النقاط وبلغ خط النهاية بأسرع وقت ممكن.',
  ],
  touchGuide: [
    'Hold a pedal and steer at the same time. Turn your phone sideways for a wider view.',
    'اضغط باستمرار على الدواسة مع التوجيه. أدر هاتفك أفقيًا لرؤية أوسع.',
  ],
  go: ['Go!', 'انطلق!'],
  rec: ['REC', 'تسجيل'],
  split: ['Run time', 'وقت السباق'],
  done: ['Run complete', 'اكتمل السباق'],
  record: ['New personal best', 'أفضل وقت جديد'],
  ready: ['Let’s go', 'انطلق'],
  recovered: ['Back on track', 'عدت إلى المسار'],
  reverse: ['Reverse', 'رجوع'],
  lost: [
    'The 3D display stopped. Reload to restore the course.',
    'توقف العرض ثلاثي الأبعاد. أعد التحميل لاستعادة المسار.',
  ],
  reload: ['Reload', 'إعادة التحميل'],
}
export function translate(lang, key) {
  return words[key][lang === 'ar' ? 1 : 0]
}

export function time(value) {
  if (!Number.isFinite(value)) return '--:--.---'
  const ms = Math.floor(value * 1000)
  const pad = (n, d = 2) => String(n).padStart(d, '0')
  return pad(Math.floor(ms / 60000)) + ':' + pad(Math.floor(ms / 1000) % 60) + '.' + pad(ms % 1000, 3)
}

export function loadPrefs(touch) {
  const prefs = {
    lang: 'en',
    graphics: touch ? 'medium' : 'high',
    muted: false,
    engine: 0.62,
    effects: 0.76,
    sensitivity: 1,
    layout: 'left',
    tutored: false,
    best: null,
  }
  try {
    const saved = JSON.parse(localStorage.getItem('fayfa.v1'))
    if (!saved) return prefs
    for (const key of ['engine', 'effects', 'sensitivity', 'muted', 'tutored']) {
      if (typeof saved[key] === typeof prefs[key]) prefs[key] = saved[key]
    }
    if (saved.best > 0 && Number.isFinite(saved.best)) prefs.best = saved.best
    if (['low', 'medium', 'high'].includes(saved.graphics)) prefs.graphics = saved.graphics
    if (saved.lang === 'ar') prefs.lang = 'ar'
    if (saved.layout === 'right') prefs.layout = 'right'
  } catch {
    /* Storage is optional in private browsing. */
  }
  return prefs
}
export function savePrefs(prefs) {
  try {
    localStorage.setItem('fayfa.v1', JSON.stringify(prefs))
  } catch {
    /* Keep session preferences. */
  }
}
