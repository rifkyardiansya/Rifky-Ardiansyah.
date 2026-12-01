# Blueprint Aplikasi Web Restoran — Comprehensive Planning Document

## 1. ARCHITECTURE OVERVIEW

**Pola:** Modular Monolith + Microservices (untuk scaling di masa depan)
**Arsitektur:** Layered Architecture (Presentation → Application → Domain → Infrastructure)
**PWA:** Offline-first dengan service worker, installable, responsive

```
┌─────────────────────────────────────────────────────────────────┐
│                     CLIENT LAYER (PWA)                          │
├──────────┬──────────┬──────────┬──────────┬────────────────────┤
│Customer  │  POS     │Booking   │Admin     │  Kitchen Display   │
│Portal    │  App     │Portal    │Dashboard │  System            │
│(Scan     │(Kasir)   │(Booking  │(Manajemen│                    │
│Barcode)  │          │+Bayar)   │Stok)     │                    │
└────┬─────┴────┬─────┴────┬─────┴────┬─────┴────────┬───────────┘
     │          │          │          │              │
     └──────────┴────┬─────┴──────────┴──────────────┘
                     │
          ┌──────────▼──────────┐
          │    API Gateway      │
          │  (Rate Limiting,    │
          │   Auth, CORS)       │
          └──────────┬──────────┘
                     │
    ┌────────────────┼─────────────────────────────┐
    │                │                │              │
┌───▼───┐      ┌────▼────┐     ┌───▼───┐    ┌─────▼─────┐
│Order  │      │Booking  │     │Stock  │    │Reporting  │
│Service│      │Service  │     │Service│    │Service    │
└───┬───┘      └────┬────┘     └───┬───┘    └─────┬─────┘
    │               │              │               │
┌───▼───────────────▼──────────────▼───────────────▼───┐
│              POSTGRESQL DATABASE                      │
│  (Main) + Redis (Cache/Session) + MinIO (Images)      │
└───────────────────────────────────────────────────────┘
```

## 2. COMPLETE TECH STACK

### Frontend (PWA)

| Component | Technology |
|-----------|-----------|
| **Framework** | Next.js 14 (App Router) — React Server Components |
| **Language** | TypeScript |
| **PWA** | Next-PWA (workbox-webpack-plugin), manifest.json, Service Workers |
| **UI Framework** | Tailwind CSS + shadcn/ui components |
| **State Management** | Zustand (client) + React Query (server state) |
| **Barcode Scanning** | QuaggaJS / ZXing (web-code-reader) + Camera API |
| **POS Interface** | Touch-optimized with react-dnd for drag-and-drop |
| **Charts** | Recharts / Chart.js |
| **Form Handling** | React Hook Form + Zod validation |
| **Offline Storage** | IndexedDB (via Dexie.js) |
| **Testing** | Jest + React Testing Library + Playwright (E2E) |
| **Build Tool** | Turbopack / Webpack |

### Backend (API)

| Component | Technology |
|-----------|-----------|
| **Runtime** | Node.js 20+ |
| **Framework** | NestJS (Module-based, TypeScript-native) |
| **API Style** | RESTful + GraphQL (Apollo Gateway for complex queries) |
| **Authentication** | JWT + OAuth2 (Google/Facebook login) + RBAC |
| **Validation** | class-validator + class-transformer |
| **ORM** | TypeORM (with PostgreSQL) |
| **Queue/Jobs** | BullMQ (for payment webhooks, notifications) |
| **File Upload** | Multer + MinIO (S3-compatible) |
| **Real-time** | Socket.io (Kitchen display, order updates) |
| **Testing** | Jest + Supertest |
| **API Docs** | Swagger/OpenAPI 3.0 |
| **Docker** | Multi-stage Dockerfile + docker-compose |

### Database

| Component | Technology |
|-----------|-----------|
| **Primary DB** | PostgreSQL 16 |
| **Cache** | Redis 7 (session, cart, rate limiting) |
| **Full-text Search** | Elasticsearch/Typesense (menu search) |
| **Object Storage** | MinIO (product images, receipts) |
| **Backup** | pg_dump + WAL archiving |

### DevOps & Infrastructure

| Component | Technology |
|-----------|-----------|
| **Container** | Docker + Docker Compose |
| **CI/CD** | GitHub Actions / GitLab CI |
| **Cloud** | AWS (EC2/ECS) or DigitalOcean Droplet |
| **Domain/DNS** | Cloudflare (SSL, CDN, DNS) |
| **Monitoring** | Prometheus + Grafana + Sentry (error tracking) |
| **Logging** | ELK Stack (Elasticsearch, Logstash, Kibana) |
| **SMS/Email** | Twilio + SendGrid |
| **Payment Gateway** | Midtrans / Xendit / Doku (Indonesia) |

## 3. MODULE DETAILS

### MODULE 1: PEMESANAN DENGAN SCAN BARCODE (Customer Portal)

**Use Case Diagram:**

```
Customer                    System
   │                          │
   ├──▶ Scan Barcode          │
   │   ├──▶ Verify Product    │
   │   │   ├──▶ Show Menu     │
   │   │   └──▶ Add to Cart   │
   │   └──▶ Invalid Code      │
   │                          │
   ├──▶ Browse Menu           │
   │   ├──▶ Category Filter   │
   │   ├──▶ Search            │
   │   └──▶ Product Detail     │
   │                          │
   ├──▶ Manage Cart           │
   │   ├──▶ Add/Remove Item   │
   │   ├──▶ Modify Quantity   │
   │   └──▶ Apply Promo       │
   │                          │
   ├──▶ Place Order           │
   │   ├──▶ Select Table      │
   │   ├──▶ Choose Payment    │
   │   ├──▶ Confirm Order      │
   │   └──▶ Receive Receipt    │
   │                          │
   └──▶ View Order History     │
       ├──▶ Past Orders        │
       └──▶ Track Delivery     │
```

**Class Diagram (Key Entities):**

```
┌─────────────┐    ┌──────────────┐    ┌──────────────┐
│   Customer   │    │    Cart      │    │   MenuItem   │
├─────────────┤    ├──────────────┤    ├──────────────┤
│- id          │    │- id          │    │- id          │
│- name        │    │- customerId  │    │- barcode     │
│- phone       │    │- items[]     │    │- name        │
│- email       │    │- createdAt   │    │- price       │
│- loyaltyPts  │    │- updatedAt   │    │- category    │
├─────────────┤    ├──────────────┤    │- image       │
│+ scanBarcode │    │+ addItem()   │    │- description │
│+ viewMenu()  │    │+ removeItem()│    │- stock       │
│+ placeOrder()│    │+ getTotal()  │    │- isActive    │
└─────────────┘    └──────────────┘    └──────────────┘
       │                   │                    │
       ▼                   ▼                    ▼
┌─────────────┐    ┌──────────────┐    ┌──────────────┐
│   Order      │    │  OrderItem   │    │  Category    │
├─────────────┤    ├──────────────┤    ├──────────────┤
│- id          │    │- id          │    │- id          │
│- orderNo     │    │- orderId     │    │- name        │
│- status      │    │- menuItemId  │    │- description │
│- totalAmount │    │- quantity    │    │- sortOrder   │
│- paymentMethod│   │- unitPrice   │    └──────────────┘
│- tableId     │    │- subtotal    │
│- createdAt   │    └──────────────┘
│- updatedAt   │
├─────────────┤    ┌──────────────┐
│+ confirm()   │    │  Promotion   │
│+ cancel()    │    ├──────────────┤
│+ pay()       │    │- id          │
└─────────────┘    │- code        │
                   │- discount%   │
                   │- validFrom   │
                   │- validUntil  │
                   │- usageLimit  │
                   │- currentUsage│
                   └──────────────┘
```

**Sequence Diagram: Scan Barcode → Order**

```
Customer          App(PWA)           API Gateway      OrderService    DB
   │                 │                    │                │            │
   │── scan barcode──▶│                    │                │            │
   │                 │── POST /api/scan ──▶│                │            │
   │                 │                    │── scan/verify─▶│            │
   │                 │                    │                │── SELECT ──▶│
   │                 │                    │                │◀── result ──│
   │                 │◀── menu data ──────│                │            │
   │◀── show menu ───│                    │                │            │
   │                 │                    │                │            │
   │── add to cart ──▶│                    │                │            │
   │                 │── POST /api/cart ─▶│                │            │
   │                 │                    │── add/item ───▶│            │
   │                 │                    │                │── INSERT ──▶│
   │                 │◀── cart updated ──│                │            │
   │◀── cart shown ──│                    │                │            │
   │                 │                    │                │            │
   │── place order ──▶│                    │                │            │
   │                 │── POST /api/order─▶│                │            │
   │                 │                    │── create/order▶│            │
   │                 │                    │                │── INSERT ──▶│
   │                 │◀── order confirmed│                │            │
   │◀── receipt      │                    │                │            │
```

### MODULE 2: APLIKASI KASIR / POS

**Use Case Diagram:**

```
Cashier                    System                     Kitchen
   │                         │                          │
   ├──▶ Login               │                          │
   ├──▶ New Transaction     │                          │
   │   ├──▶ Scan Item       │                          │
   │   ├──▶ Search Item     │                          │
   │   └──▶ Manual Entry    │                          │
   │                        │                          │
   ├──▶ Process Payment      │                          │
   │   ├──▶ Cash Payment    │                          │
   │   ├──▶ Card Payment     │                          │
   │   ├──▶ E-Wallet        │                          │
   │   └──▶ Split Payment   │                          │
   │                        │                          │
   ├──▶ Print Receipt        │                          │
   │                        │                          │
   ├──▶ Void/Refund         │                          │
   │                        │                          │
   ├──▶ Close Register       │                          │
   │   ├──▶ Z-Report        │                          │
   │   └──▶ Shift Summary   │                          │
   │                        │                          │
   └──▶ View Sales History   │                          │
       │                        │                          │
       │                    ┌─── send order ──┐         │
       └────────────────────┤─── kitchen disp ├─────────┘
                            └─────────────────┘
```

**Class Diagram (POS Module):**

```
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│   PosSession │    │ Transaction  │    │ Payment      │
├──────────────┤    ├──────────────┤    ├──────────────┤
│- id          │    │- id          │    │- id          │
│- cashierId   │    │- sessionId   │    │- transactionId│
│- openTime    │    │- orderNo     │    │- method      │
│- closeTime   │    │- customerName│    │- amount      │
│- openingCash │    │- subtotal    │    │- reference   │
│- closeCash   │    │- tax         │    │- status      │
│- closedAt    │    │- discount    │    │- timestamp   │
│- isClosed    │    │- total       │    ├──────────────┤
├──────────────┤    │- status      │    │+ process()   │
│+ open()      │    │- createdAt   │    └──────────────┘
│+ close()     │    │- updatedAt   │
│+ getZReport()│    ├──────────────┤    ┌──────────────┐
└──────────────┘    │+ void()      │    │PaymentMethod │
                    │+ refund()    │    ├──────────────┤
                    │+ addItem()   │    │- id          │
                    └──────────────┘    │- name        │
                                        │- type        │
                                        │- isActive    │
                                        └──────────────┘
                                        
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│  CashDrawer  │    │ Receipt      │    │  InventoryLog│
├──────────────┤    ├──────────────┤    ├──────────────┤
│- id          │    │- id          │    │- id          │
│- sessionId   │    │- transactionId│   │- transactionId│
│- drawerNo    │    │- items[]     │    │- productId   │
│- balance     │    │- format()    │    │- qtyChange   │
│- lastOpen    │    │- print()     │    │- reason      │
├──────────────┤    │- export()    │    │- type        │
│+ open()      │    │              │    │- timestamp   │
│+ close()     │    └──────────────┘    └──────────────┘
└──────────────┘
```

**Sequence Diagram: POS Transaction**

```
Cashier          POS App        OrderService    PaymentService   DB
  │                │                │                │            │
  │── open session ▶│               │                │            │
  │                │── POST /pos/session ▶│            │            │
  │                │                │── create ─────▶│            │
  │◀── session open│               │◀── session ──────│            │
  │                │                │                │            │
  │── scan item ───▶│               │                │            │
  │                │── POST /pos/item ▶│             │            │
  │                │                │── validate ────▶│            │
  │                │                │                │── SELECT ──▶│
  │                │◀── item added ─│                │            │
  │◀── update total│                │                │            │
  │                │                │                │            │
  │── proceed to pay▶│              │                │            │
  │                │── POST /pos/pay ▶│             │            │
  │                │                │── process ─────▶│            │
  │                │                │                │── UPDATE ──▶│
  │                │◀── payment ok ─│                │            │
  │                │                │── notify kitchen│            │
  │                │◀── confirmed ──│                │            │
  │                │                │                │            │
  │── print receipt ▶│              │                │            │
  │                │── GET /pos/receipt ▶│            │            │
  │◀── receipt      │                │                │            │
  │                │                │                │            │
  │── close session ▶│              │                │            │
  │                │── POST /pos/close▶│             │            │
  │                │                │── Z-report ────▶│            │
  │                │◀── summary     │                │            │
```

### MODULE 3: RESERVASI / BOOKING FORM DENGAN PEMBAYARAN

**Use Case Diagram:**

```
Customer                     System                      Admin
   │                           │                           │
   ├──▶ View Booking Page      │                           │
   │                           │                           │
   ├──▶ Select Date/Time       │                           │
   │    ├──▶ Check Availability│                           │
   │    └──▶ Show Slots        │                           │
   │                           │                           │
   ├──▶ Fill Booking Form      │                           │
   │    ├──▶ Guest Info        │                           │
   │    ├──▶ Party Size        │                           │
   │    ├──▶ Special Requests  │                           │
   │    └──▶ Select Package    │                           │
   │                           │                           │
   ├──▶ Make Booking Payment   │                           │
   │    ├──▶ Deposit Amount    │                           │
   │    ├──▶ Choose Payment    │                           │
   │    │   │  Gateway         │                           │
   │    └──▶ Receive Payment   │                           │
   │         Link               │                           │
   │                           │                           │
   ├──▶ Confirmation            │                           │
   │    ├──▶ Booking Confirmed │                           │
   │    ├──▶ QR Code Generated │                           │
   │    └──→ Email/SMS Notify  │                           │
   │                           │                           │
   └──▶ Manage Booking          │                           │
       ├──▶ Modify              │←── set refund policy─────│
       ├──▶ Cancel              │←── set cancellation──────│
       └──▶ Check Status        │                           │
                               │                           │
Admin                        │                           │
   ├──▶ Configure Pricing      │                           │
   │    ├──▶ Set Deposit %     │                           │
   │    ├──▶ Set Refund Rules   │                           │
   │    ├──▶ Set Cancellation   │                           │
   │    │   Policy              │                           │
   │    └──▶ Set Packages      │                           │
   │                           │                           │
   ├──▶ Manage Bookings        │                           │
   │    ├──▶ View Calendar     │                           │
   │    ├──▶ Confirm/Reject    │                           │
   │    ├──▶ Manual Override   │                           │
   │    └──▶ View Analytics    │                           │
   │                           │                           │
   └──▶ Manage Tables          │                           │
       ├──▶ Table Layout      │                           │
       ├──▶ Capacity Setup     │                           │
       └──▶ Availability       │                           │
```

**Class Diagram (Booking Module):**

```
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│   Booking     │    │   BookingPayment│  ┌──────────────┐
├──────────────┤    ├──────────────┤    │  PaymentConfig│
├──────────────┤    ├──────────────┤    ├──────────────┤
│- id          │    │- id          │    │- id          │
│- bookingCode │    │- bookingId   │    │- depositType │
│- guestName   │    │- amount      │    │- depositValue│
│- guestPhone  │    │- method      │    │- refundPolicy│
│- guestEmail  │    │- status      │    │- cancellation│
│- partySize   │    │- paidAt      │    │  Policy       │
│- date        │    │- transactionRef│  │- penalty%    │
│- timeSlot    │    │- refundedAt  │    │- minNoticeHrs│
│- tableId     │    │- refundedAmount│  ├──────────────┤
│- status      │    │- createdAt   │    │+ canRefund() │
│- specialReq  │    │- createdAt   │    │+ cancel()    │
│- packageId   │    └──────────────┘    │+ setDeposit()│
│- createdAt   │                       └──────────────┘
│- confirmedAt │                       ┌──────────────┐
├──────────────┤                       │  BookingPackage│
│+ create()    │                       ├──────────────┤
│+ modify()    │                       │- id          │
│+ cancel()    │                       │- name        │
│+ confirm()   │                       │- price       │
└──────────────┘                       │- maxGuests   │
                                       │- features[]  │
┌──────────────┐                       │- deposit%    │
│   Table       │                       └──────────────┘
├──────────────┤                       ┌──────────────┐
│- id          │                       │  TimeSlot    │
│- tableNo     │                       ├──────────────┤
│- capacity    │                       │- date        │
│- status      │                       │- startTime   │
│- floor       │                       │- endTime     │
│- x, y (pos)  │                       │- available   │
├──────────────┤                       │- reservedBy  │
│+ isAvailable │                       └──────────────┘
│+ reserve()   │
└──────────────┘
```

**Sequence Diagram: Booking + Payment**

```
Customer       App(PWA)      BookingService   PaymentGateway   AdminDB
  │               │                │               │              │
  │── view page ─▶│                │               │              │
  │               │── GET /api/booking ──▶│            │              │
  │               │                │── get-config─▶│              │
  │               │◀── config data──│               │              │
  │◀── show form ─│                │               │              │
  │               │                │               │              │
  │── fill form ─▶│                │               │              │
  │── select time ▶│               │               │              │
  │               │── check avail. ▶│              │              │
  │               │                │── query ──────▶│              │
  │               │◀── slots ──────│                │              │
  │               │                │               │              │
  │── submit booking▶│             │               │              │
  │               │── POST /api/booking ▶│          │              │
  │               │                │── validate ───▶│              │
  │               │                │── create ──────▶│              │
  │               │◀── booking created│             │              │
  │               │                │               │              │
  │── pay deposit ▶│               │               │              │
  │               │── POST /api/payment ▶│          │              │
  │               │                │── initiate ───▶│              │
  │               │◀── payment link──│              │              │
  │               │                │── notify ─────▶│              │
  │◀── payment URL│                │               │              │
  │               │                │               │              │
  │── complete pay▶│               │               │── process ──▶│
  │               │◀── callback ───│               │◀── result ──│
  │               │── POST webhook ▶│              │              │
  │               │                │── confirm ────▶│              │
  │               │                │── notify admin│              │
  │               │◀── confirmed ──│               │              │
  │◀── QR Code     │               │               │              │
```

### MODULE 4: MANAJEMEN STOK DAN BAHAN BAKU

**Use Case Diagram:**

```
Admin/Manager          System              Supplier
   │                    │                     │
   ├──▶ Dashboard       │                     │
   │    ├──▶ Stock Level │                     │
   │    ├──▶ Alerts      │                     │
   │    └──▶ Low Stock   │                     │
   │                     │                     │
   ├──▶ Manage Products │                     │
   │    ├──▶ Add Product │                     │
   │    ├──▶ Edit Product│                     │
   │    ├──▶ Categories  │                     │
   │    └──→ Menu Items  │                     │
   │                     │                     │
   ├──▶ Receive Stock   │                     │
   │    ├──▶ Create PO   │─── notify ─────▶    │
   │    ├──▶ GRN (Receive)│                  │
   │    └──▶ Update Stock│                     │
   │                     │                     │
   ├──▶ Inventory Audit  │                     │
   │    ├──▶ Stock Take  │                     │
   │    ├──▶ Adjustments │                     │
   │    └──▶ Reports     │                     │
   │                     │                     │
   ├──▶ Supplier Mgmt   │─── PO ─────────────▶│
   │    ├──▶ Add Supplier│                     │
   │    ├──▶ Prices      │                     │
   │    └──▶ Delivery    │                     │
   │                     │                     │
   └──▶ Expiry Tracking │                     │
       ├──▶ Batch Tracking│                    │
       └──▶ Alerts       │                    │
```

**Class Diagram (Stock Module):**

```
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│   Product     │    │   StockItem   │    │   Supplier   │
├──────────────┤    ├──────────────┤    ├──────────────┤
│- id          │    │- id          │    │- id          │
│- sku         │    │- productId   │    │- name        │
│- name        │    │- quantity    │    │- phone       │
│- barcode     │    │- minStock    │    │- email       │
│- unit        │    │- reorderLevel│    │- address     │
│- categoryId  │    │- unitCost    │    │- bankAcc     │
│- basePrice   │    │- location    │    │- paymentTerms│
│- isRawMaterial│   │- lastUpdated │    │- isActive    │
├──────────────┤    │- expiryDate  │    ├──────────────┤
│+ getPrice()  │    ├──────────────┤    │+ getOrders() │
│+ updateStock()│   │+ addStock()  │    └──────────────┘
│+ isLowStock()│    │+ removeStock()│
└──────────────┘    │+ adjust()    │
                    │+ checkExpiry()│
                    └──────────────┘
                    
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│   PurchaseOrder│   │  GRN          │    │ StockAdjustment│
├──────────────┤    ├──────────────┤    ├──────────────┤
│- id          │    │- id          │    │- id          │
│- poNumber    │    │- poId        │    │- productId   │
│- supplierId  │    │- receivedDate│    │- type        │
│- orderDate   │    │- receivedBy  │    │- qtyBefore   │
│- totalCost   │    │- items[]     │    │- qtyAfter    │
│- status      │    │- totalCost   │    │- reason      │
│- dueDate     │    │- status      │    │- adjustedBy  │
├──────────────┤    │- approvedBy  │    │- date        │
│+ create()    │    │- total       │    │+ approve()   │
│+ approve()   │    │- status      │    │+ process()   │
│+ cancel()    │    │- approvedBy  │    └──────────────┘
└──────────────┘    │- receivedQty │
                    └──────────────┘
```

### MODULE 5: LAPORAN KEUANGAN STANDAR AKUNTANSI

**Use Case Diagram:**

```
Admin/Accountant       System                    External
   │                    │                          │
   ├──▶ Dashboard       │                          │
   │    ├──▶ KPIs       │                          │
   │    └──▶ Summary     │                          │
   │                     │                          │
   ├──▶ Profit & Loss   │                          │
   │    ├──▶ Revenue     │                          │
   │    ├──▶ COGS        │                          │
   │    ├──▶ Gross Profit│                          │
   │    ├──▶ Operating   │                          │
   │    │   Expenses     │                          │
   │    └──▶ Net Income  │                          │
   │                     │                          │
   ├──▶ Balance Sheet   │                          │
   │    ├──▶ Assets      │                          │
   │    ├──▶ Liabilities │                          │
   │    └──▶ Equity      │                          │
   │                     │                          │
   ├──▶ Cash Flow       │                          │
   │    ├──▶ Operating   │                          │
   │    ├──▶ Investing   │                          │
   │    └──▶ Financing   │                          │
   │                     │                          │
   ├──▶ Sales Report    │                          │
   │    ├──▶ Daily       │                          │
   │    ├──▶ Monthly     │                          │
   │    ├──▶ By Product  │                          │
   │    └──▶ By Cashier  │                          │
   │                     │                          │
   ├──▶ Inventory Value │                          │
   │    ├──▶ FIFO/LIFO   │                          │
   │    └──→ COGS Calc   │                          │
   │                     │                          │
   ├──▶ Tax Report      │                          │
   │    ├──▶ PPN/PPnBM   │                          │
   │    └──▶ Export      │                          │
   │                     │                          │
   └──▶ Export/Print    │                          │
       ├──▶ PDF         │                          │
       ├──▶ Excel       │                          │
       └──→ Accounting │                          │
            System       │                          │
```

**Class Diagram (Reporting Module):**

```
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│  FinancialReport│  │ PnLStatement │    │ BalanceSheet │
├──────────────┤    ├──────────────┤    ├──────────────┤
│- id          │    │- id          │    │- id          │
│- type        │    │- startDate   │    │- asOfDate    │
│- period      │    │- endDate     │    │- assets[]    │
│- generatedAt │    │- revenue[]   │    │- liabilities[]│
│- status      │    │- cogs[]      │    │- equity[]    │
│- data        │    │- operatingExp│    │- totalAssets │
├──────────────┤    │- netIncome   │    │- totalLiab   │
│+ generate()  │    │- grossProfit │    │- equity      │
│+ export()    │    ├──────────────┤    ├──────────────┤
│+ schedule()  │    │+ generate()  │    │+ generate()  │
└──────────────┘    │+ export()    │    │+ export()    │
                    └──────────────┘    └──────────────┘
                    
┌──────────────┐    ┌──────────────┐
│   Ledger     │    │  COGS_Calculator│
├──────────────┤    ├──────────────┤
│- id          │    │- method      │
│- date        │    │- startDate   │
│- description │    │- endDate     │
│- account     │    ├──────────────┤
│- debit       │    │+ calculate() │
│- credit      │    │+ export()    │
│- balance     │    └──────────────┘
│- reference   │    ┌──────────────┐
│- type        │    │  CashFlowStmt │
└──────────────┘    ├──────────────┤
                    │- id          │
┌──────────────┐    │- period      │    ┌──────────────┐
│  CashFlowStmt│    │- operating   │    │  TaxReport   │
├──────────────┤    │- investing   │    ├──────────────┤
│- id          │    │- financing   │    │- id          │
│- period      │    │- netFlow     │    │- taxPeriod   │
│- startCash   │    │- netChange   │    │- taxType     │
│- endCash     │    │              │    │- baseAmount  │
├──────────────┤    │+ generate()  │    │- taxAmount   │
│+ generate()  │    │+ export()    │    │- status      │
│+ export()    │    └──────────────┘    │- filingDate  │
└──────────────┘                       └──────────────┘
```

## 4. DATABASE SCHEMA (ER Diagram Summary)

```
┌──────────┐     ┌──────────┐     ┌──────────┐
│ customers│     │  orders  │     │ payments │
├──────────┤     ├──────────┤     ├──────────┤
│ PK id    │◄───►│ FK cust  │     │ FK order │
│ name     │     │ PK id    │     │ PK id    │
│ phone    │     │ FK table │     │ amount   │
│ email    │     │ status   │     │ method   │
│ password │     │ total    │     │ ref_id   │
│ token    │     │ created  │     │ status   │
└──────────┘     └──────────┘     └──────────┘
      │                 │
      ▼                 ▼
┌──────────┐     ┌──────────┐     ┌──────────┐
│ order_it │     │  tables  │     │bookings  │
├──────────┤     ├──────────┤     ├──────────┤
│ PK id    │     │ PK id    │     │ PK id    │
│ FK order │     │ table_no │     │ FK cust  │
│ FK item  │     │ capacity │     │ date     │
│ qty      │     │ status   │     │ time     │
│ price    │     │ x_pos    │     │ status   │
└──────────┘     └──────────┘     └──────────┘
                                       │
                              ┌────────▼────────┐
                              │ booking_payments │
                              ├──────────────────┤
                              │ PK id            │
                              │ FK booking       │
                              │ amount           │
                              │ method           │
                              │ status           │
                              │ payment_link     │
                              │ refunded_at      │
                              └──────────────────┘
```

```
┌──────────┐     ┌──────────┐     ┌──────────┐
│ products │     │stock_items│    │suppliers │
├──────────┤     ├──────────┤     ├──────────┤
│ PK id    │◄───►│ FK prod  │     │ PK id    │
│ barcode  │     │ quantity │     │ name     │
│ name     │     │ min_lvl  │     │ contact  │
│ unit     │     │ cost     │     │ email    │
│ category │     │ unitCost │     │ address  │
│ base_cost│     │ location │     │ terms    │
└──────────┘     └──────────┘     └──────────┘
      │                    │
      ▼                    ▼
┌──────────┐     ┌──────────┐     ┌──────────┐
│ purchase │     │   grn    │     │ adjustments│
├──────────┤     │_order    │     ├──────────┤
│ PK id    │     │ PK id    │     │ PK id    │
│ FK sup   │     │ FK po    │     │ FK prod  │
│ total    │     │ status   │     │ type     │
│ status   │     │ received │     │ qty_before│
│ due_date │     │ total    │     │ qty_after │
└──────────┘     └──────────┘     │ reason   │
                                 │ approved │
                                 └──────────┘
```

```
┌──────────┐     ┌──────────┐     ┌──────────┐
│  ledger  │     │ financial│     │  tax_rep │
├──────────┤     │ _report  │     ├──────────┤
│ PK id    │     │ PK id    │     │ PK id    │
│ date     │     │ type     │     │ tax_type │
│ desc     │     │ period   │     │ base_amt │
│ account  │     │ data     │     │ tax_amt  │
│ debit    │     │ status   │     │ status   │
│ credit   │     │ generated│     │ filing   │
│ balance  │     │ at       │     │ date     │
│ reference│     └──────────┘     └──────────┘
│ type     │
└──────────┘
```

## 5. API ROUTES SUMMARY

```
/api/v1/
├── auth/
│   ├── POST /login
│   ├── POST /logout
│   ├── POST /refresh-token
│   └── POST /register
├── customer/
│   ├── POST /scan-barcode
│   ├── GET /menu/categories
│   ├── GET /menu/items
│   ├── GET /menu/items/:id
│   ├── POST /cart/items
│   ├── GET /cart
│   ├── PATCH /cart/items/:id
│   ├── DELETE /cart/items/:id
│   ├── POST /orders
│   ├── GET /orders/:id
│   └── GET /orders/history
├── pos/
│   ├── POST /sessions/open
│   ├── POST /sessions/close
│   ├── GET /sessions/current
│   ├── POST /transactions
│   ├── POST /transactions/:id/void
│   ├── POST /transactions/:id/refund
│   ├── GET /transactions/:id/receipt
│   ├── POST /payments
│   ├── GET /reports/daily-summary
│   └── GET /reports/z-report
├── booking/
│   ├── GET /availability
│   ├── POST /bookings
│   ├── GET /bookings/:code
│   ├── PATCH /bookings/:id
│   ├── DELETE /bookings/:id
│   ├── POST /bookings/:id/payment
│   ├── POST /bookings/:id/confirm
│   └── GET /bookings/admin
├── admin/
│   ├── POST /bookings/:id/approve
│   ├── PUT /settings/payment-config
│   ├── PUT /settings/refund-policy
│   ├── PUT /settings/cancellation-policy
│   ├── POST /packages
│   ├── PUT /packages/:id
│   ├── GET /tables/calendar
│   └── POST /tables/:id/availability
├── inventory/
│   ├── GET /products
│   ├── POST /products
│   ├── PUT /products/:id
│   ├── GET /products/:id/stock
│   ├── POST /purchase-orders
│   ├── GET /purchase-orders
│   ├── PUT /purchase-orders/:id/receive
│   ├── POST /suppliers
│   ├── GET /suppliers
│   ├── PUT /suppliers/:id
│   ├── GET /stock-adjustments
│   ├── POST /stock-adjustments
│   ├── GET /expiry-alerts
│   └── GET /low-stock-alerts
├── reports/
│   ├── GET /pnl
│   ├── GET /balance-sheet
│   ├── GET /cash-flow
│   ├── GET /sales-report
│   ├── GET /sales-report/by-product
│   ├── GET /sales-report/by-cashier
│   ├── GET /inventory-value
│   ├── GET /tax-report
│   ├── GET /general-ledger
│   └── POST /reports/export
└── webhooks/
    ├── POST /midtrans/callback
    ├── POST /xendit/callback
    └── POST /payment-gateway/webhook
```

## 6. COMPONENT ARCHITECTURE (UML Component Diagram)

```
┌─────────────────────────────────────────────────────────────┐
│                        CDN / CloudFront                      │
└──────────────────────┬──────────────────────────────────────┘
                       │
┌──────────────────────▼──────────────────────────────────────┐
│                    Load Balancer (Nginx)                     │
│                  (SSL Termination, Rate Limit)               │
└──────────────┬───────────────────┬──────────────────────────┘
               │                   │
┌──────────────▼──────┐  ┌────────▼────────┐
│  Frontend Cluster   │  │  Backend Cluster │
│  (Next.js PWA)      │  │  (NestJS API)    │
│                     │  │                  │
│  ┌───────────────┐  │  │  ┌───────────┐  │
│  │  Web Server   │  │  │  │API Gateway│  │
│  │  (Next.js)    │  │  │  │  Module   │  │
│  │  ┌─────────┐  │  │  │  ├───────────┤  │
│  │  │Static   │  │  │  │  │Auth       │  │
│  │  │Assets   │  │  │  │  │RateLimit  │  │
│  │  │/Cache   │  │  │  │  ├───────────┤  │
│  │  └─────────┘  │  │  │  ├───────────┤  │
│  │  ┌─────────┐  │  │  │  │Order     │  │
│  │  │SSR/SSG  │  │  │  │  │Booking   │  │
│  │  │Pages    │  │  │  │  │POS       │  │
│  │  └─────────┘  │  │  │  │Inventory │  │
│  │  ┌─────────┐  │  │  │  │Reporting │  │
│  │  │PWA      │  │  │  │  │Admin     │  │
│  │  │SW       │  │  │  │  ├───────────┤  │
│  │  └─────────┘  │  │  │  │WebSocket │  │
│  └───────────────┘  │  │  │  Module    │  │
│                      │  │  └───────────┘  │
│  Service Worker     │  │                  │
│  (IndexedDB)        │  │  ┌───────────┐  │
└──────────────────────┘  │  │BullMQ    │  │
                          │  │Queue     │  │
                          │  └───────────┘  │
                          └───────┬────────┘
                                  │
              ┌───────────────────┼───────────────────┐
              │                   │                   │
    ┌─────────▼──────┐  ┌───────▼──────┐  ┌────────▼──────┐
    │  PostgreSQL     │  │  Redis       │  │  MinIO        │
    │  (Primary)      │  │  (Cache/Sess)│  │  (Images)     │
    │  16.x           │  │  7           │  │  (S3-compat)  │
    │                 │  │              │  │               │
    │  ┌───────────┐  │  │  ┌────────┐  │  │               │
    │  │Orders     │  │  │  │Sessions│  │  │  Receipts     │
    │  │Products   │  │  │  │Cart    │  │  │  Product Images│
    │  │Payments   │  │  │  │RateLim │  │  │  Menu Images  │
    │  │Bookings   │  │  │  │Locks   │  │  │  QR Codes     │
    │  │Ledger     │  │  │  │Pub/Sub │  │  │  Export Files │
    │  │Inventory  │  │  │  └────────┘  │  │               │
    │  │Reports    │  │  │              │  │               │
    │  └───────────┘  │  └──────────────┘  └───────────────┘
    └────────────────┘
```

## 7. PWA SPECIFICATIONS

| Feature | Implementation |
|---------|---------------|
| **Manifest** | `manifest.json` — name, icons (192px, 512px), theme_color, display: standalone |
| **Service Worker** | Workbox — precaching, runtime caching, background sync |
| **Offline Mode** | Menu browsing cached, cart persists in IndexedDB |
| **Install Prompt** | `beforeinstallprompt` event handler |
| **Push Notifications** | Web Push API for booking confirmations, order updates |
| **Camera Access** | getUserMedia API for barcode scanning |
| **Responsive** | Mobile-first, breakpoints: 320px, 768px, 1024px, 1440px |
| **Touch Support** | Touch events optimized, swipe gestures for POS |
| **Performance** | Lighthouse score > 90, < 3s first contentful paint |
| **Security** | CSP headers, XSS protection, HTTPS required |

## 8. SECURITY ARCHITECTURE

```
┌─────────────────────────────────────────────┐
│              SECURITY LAYERS                 │
├─────────────────────────────────────────────┤
│                                             │
│  Layer 1: Network                           │
│  ├── WAF (Cloudflare)                       │
│  ├── DDoS Protection                        │
│  ├── IP Whitelisting (Admin)                │
│  └── VPC / Private Subnet                   │
│                                             │
│  Layer 2: Application                       │
│  ├── JWT Access + Refresh Tokens            │
│  ├── RBAC (Role-Based Access Control)       │
│  │   ├── customer, cashier, manager, admin │
│  ├── CSRF Protection                        │
│  ├── Input Validation (Zod)                 │
│  ├── SQL Injection Prevention (ORM)         │
│  └── XSS Prevention (DOMPurify)             │
│                                             │
│  Layer 3: Data                              │
│  ├── Column-level encryption (PII)          │
│  ├── Password hashing (bcrypt)              │
│  ├── PCI-DSS compliance (payment data)      │
│  ├── Audit logging                          │
│  └── Data backup (automated daily)          │
│                                             │
│  Layer 4: Payment                           │
│  ├── Tokenization (no raw card data)        │
│  ├── 3D Secure authentication               │
│  ├── Webhook signature verification          │
│  └── PCI-DSS Level 1 compliance             │
│                                             │
└─────────────────────────────────────────────┘
```

## 9. IMPLEMENTATION PHASES

### Phase 1: Foundation (Weeks 1-4)
- [ ] Project scaffolding (monorepo with Turborepo)
- [ ] Database setup and migrations
- [ ] Authentication & Authorization system
- [ ] API Gateway configuration
- [ ] Basic PWA scaffolding
- [ ] CI/CD pipeline setup

### Phase 2: Module 1 + 2 (Weeks 5-10)
- [ ] Customer portal (menu browsing, barcode scan)
- [ ] POS application (transaction processing)
- [ ] Cart management
- [ ] Order flow & kitchen display
- [ ] Receipt printing (thermal)
- [ ] Basic reporting (daily sales)

### Phase 3: Module 3 (Weeks 11-14)
- [ ] Booking system (calendar, availability)
- [ ] Payment integration (Midtrans/Xendit)
- [ ] Admin configuration (pricing, policies)
- [ ] Email/SMS notifications
- [ ] QR code generation
- [ ] Booking management dashboard

### Phase 4: Module 4 (Weeks 15-18)
- [ ] Product & inventory management
- [ ] Supplier management
- [ ] Purchase order workflow
- [ ] GRN (Goods Received Note)
- [ ] Stock adjustment & audit
- [ ] Expiry & low-stock alerts
- [ ] Integration with POS orders → stock deduction

### Phase 5: Module 5 (Weeks 19-22)
- [ ] Double-entry ledger system
- [ ] P&L Statement generation
- [ ] Balance Sheet
- [ ] Cash Flow Statement
- [ ] Sales reports (by product, cashier, time)
- [ ] Inventory valuation (FIFO/LIFO)
- [ ] Tax reporting (PPN/PPnBM)
- [ ] PDF/Excel export
- [ ] Financial dashboard

### Phase 6: Polish & Deployment (Weeks 23-26)
- [ ] PWA optimization & testing
- [ ] Performance tuning
- [ ] Security audit
- [ ] User acceptance testing
- [ ] Documentation
- [ ] Production deployment

## 10. PROJECT STRUCTURE (Monorepo)

```
restaurant-app/
├── apps/
│   ├── web/                    # Next.js PWA (Frontend)
│   │   ├── src/
│   │   │   ├── app/            # App Router pages
│   │   │   ├── components/     # React components
│   │   │   ├── hooks/          # Custom hooks
│   │   │   ├── lib/            # Utilities, API clients
│   │   │   ├── sw/             # Service Worker
│   │   │   └── types/          # TypeScript types
│   │   ├── public/
│   │   ├── next.config.js
│   │   ├── manifest.json
│   │   └── package.json
│   │
│   └── api/                    # NestJS Backend
│       ├── src/
│       │   ├── modules/
│       │   │   ├── auth/
│       │   │   ├── order/
│       │   │   ├── pos/
│       │   │   ├── booking/
│       │   │   ├── inventory/
│       │   │   ├── reporting/
│       │   │   ├── admin/
│       │   │   └── webhook/
│       │   ├── common/
│       │   │   ├── decorators/
│       │   │   ├── guards/
│       │   │   ├── interceptors/
│       │   │   ├── pipes/
│       │   │   └── filters/
│       │   ├── config/
│       │   ├── database/
│       │   ├── queue/
│       │   └── gateway/
│       └── package.json
│
├── packages/
│   ├── shared/                 # Shared TypeScript types & utilities
│   │   ├── types/
│   │   ├── constants/
│   │   └── utils/
│   │
│   ├── ui/                     # Shared UI components (shadcn)
│   │   └── components/
│   │
│   └── eslint-config/          # Shared ESLint config
│
├── docker/
│   ├── frontend.Dockerfile
│   ├── backend.Dockerfile
│   └── nginx.conf
│
├── docker-compose.yml
├── docker-compose.prod.yml
├── turbo.json
├── package.json
├── .github/
│   └── workflows/
│       ├── ci.yml
│       └── deploy.yml
└── README.md
```

## 11. TECHNICAL CONSTRAINTS & DECISIONS

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Language** | TypeScript | Type safety across full stack |
| **Framework** | Next.js + NestJS | Best of both SSR and modular backend |
| **Database** | PostgreSQL | ACID compliance for financial data |
| **PWA** | Next.js PWA | Native PWA support, no separate codebase |
| **State** | Zustand + React Query | Lightweight, minimal boilerplate |
| **Barcode** | ZXing (web-code-reader) | Active maintenance, multi-format |
| **Queue** | BullMQ | Redis-based, reliable job processing |
| **ORM** | TypeORM | Native TypeScript, extensive relations |
| **Payment** | Midtrans/Xendit | Indonesian market, comprehensive docs |
| **Testing** | Jest + Playwright | Unit + E2E coverage |
| **Deployment** | Docker on VPS | Cost-effective, full control |

## 12. KEY INTEGRATION POINTS

1. **POS → Stock**: Every transaction automatically deducts inventory
2. **Booking → POS**: Confirmed booking links to table and pre-orders
3. **Booking → Payment**: Webhook-driven payment confirmation
4. **Order → Accounting**: Double-entry bookkeeping on every transaction
5. **Stock → COGS**: Inventory movements feed into cost calculations
6. **All Modules → Reporting**: Unified financial dashboard aggregates data

---

*Document Version: 1.0 | Created: September 2026 | Status: Planning Phase*
