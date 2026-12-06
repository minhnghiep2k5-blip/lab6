# Lab 6: Kiểm thử & Phân tích Mã nguồn Tĩnh trong DevOps

- **Họ và tên:** Nguyễn Văn Nghiệp
- **MSSV:** DTC235180135

---

## Cấu trúc dự án (đúng theo yêu cầu nộp bài)

```text
Lab6_Nguyễn Văn Nghiệp_DTC235180135/
├── server.js                        # Sample Student API (Node.js + Express)
├── package.json                     # Dependencies (express, cors, newman)
├── Student-API-Tests.json           # Postman Collection v2.1 (5 requests, 12 assertions)
├── sonar-project.properties         # Cấu hình phân tích tĩnh SonarQube
├── newman-report.json               # Kết quả chạy Newman CLI (5/5 requests, 12/12 pass)
├── zap-report.html                  # Báo cáo quét bảo mật OWASP ZAP (DAST)
├── ci-test.sh                       # Script CI tích hợp 4 stages (SAST + API + DAST)
├── screenshots/
│   ├── 01-newman-pass.png           # Kết quả Newman CLI (12/12 assertions pass)
│   ├── 02-zap-alerts.png            # Báo cáo OWASP ZAP Alerts
│   ├── 03-sonarqube-dashboard.png   # SonarQube Dashboard (Quality Gate Passed)
│   ├── 04-sonarqube-issues.png      # SonarQube Security Hotspots
│   └── 05-comparison-table.png      # Bảng so sánh 3 loại kiểm thử
├── .github/workflows/ci.yml         # GitHub Actions CI pipeline
├── ho_ten_mssv.txt                  # Thông tin sinh viên
└── README.md                        # Tài liệu hướng dẫn & báo cáo Lab 6
```

---

## Kết quả thực hiện từng bước

### Bước 1 & 2: Sample API + Postman / Newman CLI
- Sample API (`server.js`) cung cấp đầy đủ các endpoints `/api/students`, `/api/students/:id`, `/api/search?q=`, `/api/debug`.
- Postman Collection (`Student-API-Tests.json`) gồm **5 requests** và **12 assertions** (có sử dụng biến `{{base_url}}`).
- Kết quả chạy `newman`: **5/5 requests PASS**, **12/12 assertions PASS** (`0 failed`), thời gian chạy **1.91s** — lưu tại `newman-report.json`.

![Newman Pass](screenshots/01-newman-pass.png)

---

### Bước 3: Quét bảo mật DAST với OWASP ZAP (`v2.17.1`)
- Khởi chạy OWASP ZAP (Docker `ghcr.io/zaproxy/zaproxy:stable`), thực hiện Spider (`100%`) và Active Scan (`100%`) nhắm vào Student API.
- Tổng số cảnh báo phát hiện: **10 loại cảnh báo / 61 alert instances** (xuất ra `zap-report.html`):
  - **High (1):** `Cross Site Scripting (Reflected)` tại `/api/search?q=`
  - **Medium (5 loại / 17 instances):** `Content Security Policy (CSP) Header Not Set`, `Cross-Domain Misconfiguration`, `CSP: Failure to Define Directive with No Fallback`, `HTTP Only Site`, `Missing Anti-clickjacking Header`
  - **Low (3 loại / 19 instances):** `Cross Site Scripting Weakness (Persistent in JSON Response)`, `Server Leaks Information via "X-Powered-By" HTTP Response Header Field(s)`, `X-Content-Type-Options Header Missing`
  - **Informational (1 loại / 24 instances):** `User Agent Fuzzer`

![OWASP ZAP Alerts](screenshots/02-zap-alerts.png)

---

### Bước 4: Phân tích mã nguồn tĩnh SAST với SonarQube (`v9.9.8 LTS`)
- Khởi chạy SonarQube (`sonarqube:lts-community`) tại `http://localhost:9000`, cấu hình project `devops-lab6` và chạy phân tích bằng `sonarsource/sonar-scanner-cli`.
- Kết quả phân tích trên `server.js` (**74** lines of code):
  - **Quality Gate:** Passed (`OK`)
  - **Bugs:** `0` | **Vulnerabilities:** `0` | **Code Smells:** `0` | **Duplications:** `0.0%`
  - **Security Hotspots:** `2` (Priority: `LOW`):
    1. Line 3 (`server.js`): `Make sure disclosing the fingerprinting of this web technology is safe here.` (Express `X-Powered-By`)
    2. Line 6 (`server.js`): `Make sure that enabling CORS is safe here.` (`javascript:S5122` — `app.use(cors())`)

![SonarQube Dashboard](screenshots/03-sonarqube-dashboard.png)
![SonarQube Security Hotspots](screenshots/04-sonarqube-issues.png)

---

### Bước 5: Tự động hóa CI Pipeline (`ci-test.sh` & GitHub Actions)
- `ci-test.sh` tự động chạy tuần tự 4 giai đoạn:
  1. `[1/4]` SAST — SonarQube Static Analysis
  2. `[2/4]` Start API Server (`node server.js`)
  3. `[3/4]` API Functional Test — Newman (`newman-report.json`)
  4. `[4/4]` DAST — OWASP ZAP Spider + Active Scan (`zap-report.html`)
- Kèm GitHub Actions workflow tại `.github/workflows/ci.yml` tự động chạy kiểm thử API mỗi khi push/PR lên nhánh `main`.

---

### Bước 6: Bảng So sánh 3 Loại Kiểm thử

| Tiêu chí | Postman/Newman | OWASP ZAP (`v2.17.1`) | SonarQube (`v9.9.8 LTS`) |
|----------|:---:|:---:|:---:|
| **Loại** | Functional Test | DAST (Security) | SAST (Static) |
| **Chạy ứng dụng?** | ✅ Có | ✅ Có | ❌ Không |
| **Phát hiện gì?** | API sai logic, sai status code, sai JSON schema, thời gian phản hồi | Reflected XSS, XSS trong JSON, thiếu CSP / X-Frame-Options / X-Content-Type-Options, lộ `X-Powered-By`, CORS misconfiguration | Bugs, Code Smells, Vulnerabilities, Security Hotspots (`javascript:S5122` CORS, fingerprinting Express), Duplications |
| **Cần source code?** | ❌ Không (chỉ cần API) | ❌ Không (chỉ cần URL) | ✅ Có |
| **Giai đoạn CI** | Sau deploy | Sau deploy | Trước build |
| **Thời gian chạy** | ~1.9s | ~3 phút (Spider + Active Scan) | ~1m56s (phân tích) |
| **Tự động hóa được?** | ✅ Newman CLI | ✅ ZAP API / Docker | ✅ SonarScanner CLI |
| **Số issues tìm thấy** | **5/5 requests PASS, 12/12 assertions PASS** (`0` failed) | **10 loại / 61 alerts**: **1 High** (Reflected XSS ở `/api/search`), **5 Medium** (17), **3 Low** (19), **1 Info** (24) | **0 Bugs**, **0 Vulnerabilities**, **0 Code Smells**, **2 Security Hotspots**, `0.0%` Duplications |

![Bảng So sánh](screenshots/05-comparison-table.png)

### Kết luận DevOps
- **SAST (SonarQube)** chạy sớm trước build để kiểm soát chất lượng mã nguồn và security hotspots, nhưng không phát hiện được lỗ hổng runtime như Reflected XSS tại `/api/search`.
- **Functional Test (Postman/Newman)** xác minh API hoạt động đúng hợp đồng nghiệp vụ (12/12 assertions pass).
- **DAST (OWASP ZAP)** kiểm thử trên ứng dụng đang chạy, phát hiện được lỗi **High Reflected XSS** và các thiếu sót HTTP Security Headers.
- **Cả 3 loại kiểm thử đều cần thiết** và bổ trợ cho nhau trong pipeline DevSecOps.
