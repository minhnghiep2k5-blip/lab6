# Lab 6: Kiểm thử & Phân tích Mã nguồn Tĩnh trong DevOps

- **Họ và tên:** Nguyễn Văn Nghiệp
- **MSSV:** DTC235180135

---

## Cấu trúc dự án

```text
Lab6_Nguyễn Văn Nghiệp_DTC235180135/
├── server.js                        # Sample Student API (Node.js + Express)
├── package.json                     # Dependencies (express, cors, newman)
├── Student-API-Tests.json           # Postman Collection v2.1 (5 requests, 12 assertions)
├── newman-report.json               # Kết quả chạy Newman CLI
├── sonar-project.properties         # Cấu hình phân tích tĩnh SonarQube
├── zap-report.html                  # Báo cáo quét bảo mật OWASP ZAP (DAST)
├── ci-test.sh                       # Script CI tích hợp 4 stages (SAST + API + DAST)
├── .github/workflows/ci.yml         # GitHub Actions CI pipeline
├── screenshots/                     # Ảnh chụp màn hình kết quả các bước
├── ho_ten_mssv.txt                  # Thông tin sinh viên
└── README.md                        # Tài liệu hướng dẫn & bảng so sánh
```

---

## Hướng dẫn chạy nhanh

### 1. Cài đặt dependencies & chạy Sample API

```bash
npm install
npm start
```

Kiểm tra nhanh:
```bash
curl http://localhost:3000/api/students
```

### 2. Chạy API Functional Test với Newman CLI

```bash
npm run test:api
# hoặc
npx newman run Student-API-Tests.json --reporters cli,json --reporter-json-export newman-report.json
```

### 3. Quét bảo mật DAST với OWASP ZAP

- Khởi động OWASP ZAP (proxy mặc định `http://localhost:8080`, tắt API key hoặc truyền API key).
- Chạy Automated Scan vào `http://localhost:3000` (hoặc chạy qua `ci-test.sh`).
- Xuất báo cáo HTML thành `zap-report.html`.

### 4. Phân tích mã nguồn tĩnh SAST với SonarQube

```bash
docker run -d --name lab6-sonarqube -p 9000:9000 -e SONAR_ES_BOOTSTRAP_CHECKS_DISABLE=true sonarqube:lts-community
```

Sau khi tạo project `devops-lab6` và token trên `http://localhost:9000`, chạy:
```bash
npx sonar-scanner -Dsonar.token=<YOUR_SONARQUBE_TOKEN>
```

### 5. Chạy CI Pipeline tổng hợp

```bash
bash ci-test.sh
```

---

## Bảng So sánh 3 Loại Kiểm thử (Bước 6)

| Tiêu chí | Postman/Newman | OWASP ZAP | SonarQube |
|----------|:---:|:---:|:---:|
| **Loại** | Functional Test | DAST (Security) | SAST (Static) |
| **Chạy ứng dụng?** | ✅ Có | ✅ Có | ❌ Không |
| **Phát hiện gì?** | API sai logic, sai status code, sai schema/response time | XSS, SQL Injection, lộ thông tin (`/api/debug`), thiếu security headers (CSP, X-Frame-Options) | Bugs, Code Smells, Security Hotspots, Vulnerabilities, Duplications |
| **Cần source code?** | ❌ Không (chỉ cần API endpoint) | ❌ Không (chỉ cần URL đang chạy) | ✅ Có |
| **Giai đoạn CI** | Sau deploy / staging | Sau deploy / staging | Trước build / PR check |
| **Thời gian chạy** | ~1–2s | ~30s–2 phút | ~30s |
| **Tự động hóa được?** | ✅ Newman CLI | ✅ ZAP API / Docker | ✅ SonarScanner CLI |
| **Kết quả trên Student API** | 5/5 requests pass, 12/12 assertions pass (0 failed) | Phát hiện các lỗ hổng: Reflected XSS (`/api/search`), Information Disclosure (`/api/debug`), thiếu security headers (CSP, X-Frame-Options, X-Content-Type-Options) | Phát hiện Code Smells & Security Hotspots (CORS allow all origins, debug endpoint lộ `process.env`, biến `students` dùng `let` không reassign) |

### Kết luận DevOps

- **SAST (SonarQube)** chạy sớm trước build để phát hiện sớm lỗi cú pháp, code smells và security hotspots ngay trong mã nguồn.
- **API Functional Test (Postman/Newman)** chạy sau khi ứng dụng khởi động/deploy để xác minh logic nghiệp vụ và hợp đồng API (status code, JSON schema, thời gian phản hồi).
- **DAST (OWASP ZAP)** chạy trên ứng dụng đang hoạt động để mô phỏng tấn công thực tế và phát hiện lỗ hổng runtime (XSS, cấu hình header bảo mật, lộ thông tin).
- **Cả 3 loại kiểm thử đều bổ trợ cho nhau** và không thể thay thế lẫn nhau trong quy trình DevOps (DevSecOps).
