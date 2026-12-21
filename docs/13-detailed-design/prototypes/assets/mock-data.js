/* Synthetic data for the prototypes (test-strategy §4 "Test data rules": no real PII, fake phone
   range, BDT prices). Money is in minor units (paisa), as on the API. The VAT rate is an example
   value from the tax fixture, not a decided rate (G-TAX, APR-003). */
window.MOCK = {
  tenant: { name: "Tenant A", brand: { en: "Test Kitchen", bn: "টেস্ট কিচেন" } },
  branch: { name: { en: "Dhanmondi branch", bn: "ধানমন্ডি শাখা" }, operatingMode: "LIVE", businessDate: "2026-12-21" },
  tax: { label: { en: "VAT", bn: "ভ্যাট" }, ratePct: 5, inclusive: false, example: true },
  serviceChargePct: 0,
  register: { code: "R1", invoicePrefix: "DHK1-R1-" },
  staff: [
    { id: "u1", name: "Cashier 01", role: "CASHIER" },
    { id: "u2", name: "Supervisor 01", role: "SUPERVISOR" },
    { id: "u3", name: "Waiter 03", role: "WAITER" },
    { id: "u4", name: "Manager 01", role: "BRANCH_MANAGER" }
  ],
  categories: [
    { id: "c1", en: "Starters", bn: "স্টার্টার" },
    { id: "c2", en: "Rice & biryani", bn: "ভাত ও বিরিয়ানি" },
    { id: "c3", en: "Mains", bn: "মেইন কোর্স" },
    { id: "c4", en: "Desserts", bn: "ডেজার্ট" },
    { id: "c5", en: "Drinks", bn: "পানীয়" }
  ],
  modifierGroups: {
    spice: { en: "Spice level", bn: "ঝালের মাত্রা", min: 1, max: 1, options: [
      { id: "m1", en: "Mild", bn: "কম ঝাল", price: 0 }, { id: "m2", en: "Medium", bn: "মাঝারি", price: 0 }, { id: "m3", en: "Hot", bn: "বেশি ঝাল", price: 0 }] },
    extras: { en: "Extras", bn: "অতিরিক্ত", min: 0, max: 3, options: [
      { id: "m4", en: "Extra egg", bn: "অতিরিক্ত ডিম", price: 3000 }, { id: "m5", en: "Extra raita", bn: "অতিরিক্ত রায়তা", price: 4000 }, { id: "m6", en: "Borhani (glass)", bn: "বোরহানি (গ্লাস)", price: 8000 }] },
    size: { en: "Size", bn: "সাইজ", min: 1, max: 1, options: [
      { id: "m7", en: "Half", bn: "হাফ", price: 0 }, { id: "m8", en: "Full", bn: "ফুল", price: 18000 }] }
  },
  products: [
    { id: "p1", cat: "c1", en: "Chicken spring roll (4 pcs)", bn: "চিকেন স্প্রিং রোল (৪ পিস)", price: 28000, tags: [], station: "KITCHEN", emoji: "🥟" },
    { id: "p2", cat: "c1", en: "Vegetable pakora", bn: "সবজি পাকোড়া", price: 22000, tags: ["veg"], station: "KITCHEN", emoji: "🥬" },
    { id: "p3", cat: "c1", en: "Beef shami kabab (2 pcs)", bn: "বিফ শামি কাবাব (২ পিস)", price: 32000, tags: [], station: "GRILL", emoji: "🍢" },
    { id: "p4", cat: "c2", en: "Mutton kacchi biryani", bn: "মাটন কাচ্চি বিরিয়ানি", price: 45000, tags: [], station: "KITCHEN", groups: ["size", "extras"], emoji: "🍛" },
    { id: "p5", cat: "c2", en: "Chicken biryani", bn: "চিকেন বিরিয়ানি", price: 32000, tags: [], station: "KITCHEN", groups: ["size", "extras"], emoji: "🍛" },
    { id: "p6", cat: "c2", en: "Beef tehari", bn: "বিফ তেহারি", price: 26000, tags: ["spicy"], station: "KITCHEN", groups: ["spice"], soldOut: true, emoji: "🍚" },
    { id: "p7", cat: "c2", en: "Plain polao", bn: "সাদা পোলাও", price: 15000, tags: ["veg"], station: "KITCHEN", emoji: "🍚" },
    { id: "p8", cat: "c3", en: "Chicken roast", bn: "চিকেন রোস্ট", price: 24000, tags: [], station: "KITCHEN", emoji: "🍗" },
    { id: "p9", cat: "c3", en: "Beef rezala", bn: "বিফ রেজালা", price: 38000, tags: ["spicy"], station: "KITCHEN", groups: ["spice"], emoji: "🥘" },
    { id: "p10", cat: "c3", en: "Grilled chicken (half) with naan", bn: "গ্রিল চিকেন (হাফ) ও নান", price: 42000, tags: [], station: "GRILL", groups: ["spice"], emoji: "🍗" },
    { id: "p11", cat: "c3", en: "Mixed vegetable curry", bn: "মিক্সড সবজি", price: 18000, tags: ["veg"], station: "KITCHEN", emoji: "🥗" },
    { id: "p12", cat: "c4", en: "Firni", bn: "ফিরনি", price: 12000, tags: ["veg"], station: "KITCHEN", emoji: "🍮" },
    { id: "p13", cat: "c4", en: "Mishti doi", bn: "মিষ্টি দই", price: 10000, tags: ["veg"], station: "KITCHEN", emoji: "🍨" },
    { id: "p14", cat: "c5", en: "Borhani", bn: "বোরহানি", price: 8000, tags: ["veg"], station: "BAR", emoji: "🥛" },
    { id: "p15", cat: "c5", en: "Lemon mint cooler", bn: "লেবু-পুদিনা কুলার", price: 15000, tags: ["veg"], station: "BAR", emoji: "🍋" },
    { id: "p16", cat: "c5", en: "Mineral water 500 ml", bn: "মিনারেল ওয়াটার ৫০০ মিলি", price: 3000, tags: ["veg"], station: "BAR", emoji: "💧" }
  ],
  floors: [{ id: "f1", en: "Ground floor", bn: "নিচতলা" }, { id: "f2", en: "First floor", bn: "দোতলা" }],
  tables: [
    { no: "T01", floor: "f1", seats: 2, state: "AVAILABLE" },
    { no: "T02", floor: "f1", seats: 4, state: "OCCUPIED", guests: 3, since: 34, waiter: "Waiter 03" },
    { no: "T03", floor: "f1", seats: 4, state: "OCCUPIED", guests: 4, since: 12, waiter: "Waiter 03", qr: true },
    { no: "T04", floor: "f1", seats: 6, state: "BILL_REQUESTED", guests: 5, since: 58, waiter: "Waiter 03" },
    { no: "T05", floor: "f1", seats: 4, state: "OCCUPIED", guests: 2, since: 21, waiter: "Waiter 03", qr: true, request: "Call waiter" },
    { no: "T06", floor: "f1", seats: 2, state: "CLEANING" },
    { no: "T07", floor: "f1", seats: 4, state: "AVAILABLE" },
    { no: "T08", floor: "f1", seats: 8, state: "RESERVED" },
    { no: "T11", floor: "f2", seats: 4, state: "AVAILABLE" },
    { no: "T12", floor: "f2", seats: 4, state: "OCCUPIED", guests: 4, since: 40, waiter: "Waiter 03" },
    { no: "T13", floor: "f2", seats: 6, state: "AVAILABLE" },
    { no: "T14", floor: "f2", seats: 2, state: "AVAILABLE" }
  ],
  tickets: [
    { no: "A-112", table: "T02", fire: 2, station: "KITCHEN", age: 4, items: [{ q: 2, en: "Mutton kacchi biryani", mods: ["Full", "Extra raita"] }, { q: 1, en: "Chicken roast", mods: [] }] },
    { no: "A-113", table: "T05", fire: 1, station: "KITCHEN", age: 9, source: "QR", items: [{ q: 1, en: "Beef rezala", mods: ["Hot"] }, { q: 2, en: "Plain polao", mods: [] }] },
    { no: "A-109", table: "T12", fire: 1, station: "KITCHEN", age: 17, items: [{ q: 1, en: "Mixed vegetable curry", mods: [] }, { q: 1, en: "Chicken biryani", mods: ["Half"], void: true }, { q: 2, en: "Firni", mods: [] }] },
    { no: "TA-031", table: "Takeaway", fire: 1, station: "KITCHEN", age: 6, reprint: true, items: [{ q: 3, en: "Chicken biryani", mods: ["Full"] }] }
  ],
  devices: [
    { name: "POS counter 1", mode: "POS", state: "ACTIVE", lastSeen: "now", app: "1.0.0" },
    { name: "Waiter phone 1", mode: "WAITER", state: "ACTIVE", lastSeen: "1 min", app: "1.0.0" },
    { name: "KDS kitchen", mode: "KDS", state: "ACTIVE", lastSeen: "now", app: "1.0.0" },
    { name: "KDS grill", mode: "KDS", state: "PENDING", lastSeen: "—", app: "—" }
  ]
};
