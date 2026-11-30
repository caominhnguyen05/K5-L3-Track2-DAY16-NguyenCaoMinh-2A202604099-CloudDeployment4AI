# Báo cáo Day 16 · Triển khai chatbot trên cloud

## Lượt chạy

| Trường | Giá trị |
| --- | --- |
| Họ tên và MSSV | Nguyễn Cao Minh - 2A202604099 |
| Cloud và cách triển khai | AWS CLI (`./aws/lab.sh deploy v1`, CloudFormation + ECR + ECS Fargate + CloudWatch) |
| Tên lab và Region | `day16-2a202604099` - `us-east-1` |
| Release, provider và model | `v1` - `openai` - `gpt-4o-mini` |
| Image digest | `sha256:b5259c69c995e38d5cf07e9228b9bd43d7940443bd96a8e9a87d1a6d3f3b23ae` |

## Deploy và kiểm chứng API

Dán dòng xác nhận deploy và kết quả `DAY16_SMOKE` từ lượt chạy cloud.

Dòng xác nhận deploy:

```
Successfully created/updated stack - day16-2a202604099
Deployed v1 (sha256:b5259c69c995e38d5cf07e9228b9bd43d7940443bd96a8e9a87d1a6d3f3b23ae). Run aws/lab.sh endpoint to get the task URL.
```

Dịch vụ đang chạy trên ECS Fargate (`aws ecs describe-services --cluster day16-2a202604099 --services chatbot`):

```json
{
    "status": "ACTIVE",
    "desired": 1,
    "running": 1,
    "launchType": "FARGATE",
    "taskDef": "arn:aws:ecs:us-east-1:<ACCOUNT_ID>:task-definition/day16-2a202604099:1",
    "rollout": "COMPLETED"
}
```

Image trong ECR (`aws ecr describe-images --repository-name day16-2a202604099`):

```json
{
    "tags": ["v1"],
    "digest": "sha256:b5259c69c995e38d5cf07e9228b9bd43d7940443bd96a8e9a87d1a6d3f3b23ae",
    "pushed": "2026-11-30T21:19:02+07:00"
}
```

Stack CloudFormation `day16-2a202604099`: `UPDATE_COMPLETE`, với `Release=v1`, `LlmProvider=openai`, `LlmModel=gpt-4o-mini`, `KeyStore=secretsmanager`, `ImageDigest` trùng digest ở trên.

Kết quả `DAY16_SMOKE` (`./aws/lab.sh verify`):

```
DAY16_SMOKE {"status": "ok", "version": "v1", "model": "gpt-4o-mini", "provider": "openai", "request_id": "9108cfb5b6244caeb34fce2b4ead7e5d", "reply": "Triển khai chatbot trên cloud gồm các bước sau:\n\n### Trên AWS:\n1. Sử dụng ECR để lưu trữ hình ảnh.\n2. ECS lên lịch dịch vụ.\n3. Fargate cung cấp tính toán.\n4. CloudWatch nhận log.\n\n### Trên Google Cloud:\n1. Sử dụng Artifact Registry để lưu trữ hình ảnh.\n2. Cloud Run phục vụ container.\n3. Cloud Logging nhận log.\n\n### Về bí mật:\nCung cấp thông tin xác thực khi container khởi động và giữ giá trị của chúng ra khỏi hình ảnh và log ứng dụng."}
```

| Kiểm tra | Kết quả |
| --- | --- |
| Health (`/healthz`) | Đạt. `verify` chỉ in `DAY16_SMOKE` sau khi health trả 200, và log ghi `GET /healthz 200 OK` |
| Release, provider, model (`/version`) | `v1` · `openai` · `gpt-4o-mini`, khớp tham số deploy |
| Câu trả lời từ `/chat` | Có câu trả lời thật do `gpt-4o-mini` sinh ra trên task Fargate |
| `request_id` | `9108cfb5b6244caeb34fce2b4ead7e5d` |

## Đối chiếu log

Dán dòng `chat_ok` khớp `request_id`. Ghi lại release và `tool_calls`.

Nguồn: CloudWatch Logs, log group `/ecs/day16-2a202604099` (Region `us-east-1`), lấy bằng `./aws/lab.sh logs | grep chat_ok`:

```
2026-11-30T15:11:24.468000+00:00 ecs/chatbot/63f614111b3a4a90af68c2330abf6a6e INFO:     chat_ok request_id=9108cfb5b6244caeb34fce2b4ead7e5d version=v1 latency_ms=8802 tool_calls=4
```

Các dòng access log của lượt `verify` trong cùng log stream (IP máy học viên đã che):

```
2026-11-30T15:11:14.477000+00:00 ecs/chatbot/63f614111b3a4a90af68c2330abf6a6e INFO:     <STUDENT_IP>:51601 - "GET /healthz HTTP/1.1" 200 OK
2026-11-30T15:11:15.048000+00:00 ecs/chatbot/63f614111b3a4a90af68c2330abf6a6e INFO:     <STUDENT_IP>:51602 - "GET /version HTTP/1.1" 200 OK
2026-11-30T15:11:24.468000+00:00 ecs/chatbot/63f614111b3a4a90af68c2330abf6a6e INFO:     chat_ok request_id=9108cfb5b6244caeb34fce2b4ead7e5d version=v1 latency_ms=8802 tool_calls=4
2026-11-30T15:11:24.468000+00:00 ecs/chatbot/63f614111b3a4a90af68c2330abf6a6e INFO:     <STUDENT_IP>:51603 - "POST /chat HTTP/1.1" 200 OK
```

| Trường | Giá trị |
| --- | --- |
| `request_id` | `9108cfb5b6244caeb34fce2b4ead7e5d`, trùng với `DAY16_SMOKE` |
| Release | `v1`, trùng với `/version` |
| `tool_calls` | `4` |
| `latency_ms` | `8802` (khoảng 8,8 giây, gồm thời gian gọi OpenAI và 4 lần gọi tool) |
| Log stream | `ecs/chatbot/63f614111b3a4a90af68c2330abf6a6e`, tức task Fargate đang chạy service `chatbot` |

Các dòng `GET /healthz` từ `127.0.0.1` mỗi 10 giây là health check của container (khai báo trong task definition), không phải request của học viên.

## Danh tính, đường request và secret

- **Danh tính deploy:** IAM user `day16-cli` (`AdministratorAccess`) trong AWS account cá nhân, dùng qua AWS CLI profile `day16`. User này chạy `aws/lab.sh`. Script gọi CloudFormation để tạo stack (VPC, ECR, ECS, IAM role, log group), push image lên ECR và tạo secret. Không dùng access key của root.
- **Danh tính runtime:** IAM role `TaskExecutionRole` do CloudFormation tạo. Chỉ dịch vụ `ecs-tasks.amazonaws.com` được assume role này, với điều kiện `aws:SourceAccount` là account của lab. Role chỉ có quyền kéo image từ đúng ECR repo của stack (`ecr:GetAuthorizationToken` dùng `Resource: '*'` vì action này không hỗ trợ giới hạn theo resource), ghi log vào log group `/ecs/day16-2a202604099` và `secretsmanager:GetSecretValue` trên đúng ARN secret của lab. Container không có task role vì code chỉ gọi provider LLM, không gọi AWS API.
- **Đường request:** máy học viên → Internet → public IPv4 của task Fargate, cổng TCP 8080. Security group chỉ nhận từ IPv4 `/32` của học viên. Request đi vào container FastAPI `chatbot` trong subnet public của VPC lab, container gọi OpenAI qua HTTPS outbound (Internet Gateway), rồi trả response kèm `request_id`. Container ghi dòng `chat_ok` ra stdout, và driver `awslogs` đẩy dòng đó vào CloudWatch Logs.
- **Key:** học viên tự tạo secret `day16/day16-2a202604099/llm-api-key/openai` trong AWS Secrets Manager bằng `./aws/lab.sh create-secret`, lấy key từ `.env` trên máy cá nhân. Task definition chỉ chứa ARN secret trong mục `Secrets`. Khi task khởi động, ECS dùng execution role để đọc secret và inject vào container thành biến môi trường `LLM_API_KEY`. Key không nằm trong image, template hay báo cáo.

## Dọn tài nguyên

Ghi lệnh, tên lab và bằng chứng hoàn tất. Với AWS, thêm kết quả xóa secret bạn đã tạo.

```
$ ./aws/lab.sh destroy
cleanup_ok lab=day16-2a202604099
```

```
$ aws secretsmanager delete-secret --secret-id "$AWS_LLM_SECRET_ARN"
{
    "ARN": "arn:aws:secretsmanager:us-east-1:<ACCOUNT_ID>:secret:day16/day16-2a202604099/llm-api-key/openai-Be65e0",
    "Name": "day16/day16-2a202604099/llm-api-key/openai",
    "DeletionDate": "2026-12-30T22:32:04.064000+07:00"
}
```

## Phần tự chọn hoặc lỗi còn gặp

Nếu có, ghi kết quả `v1 → v2 → v1` hoặc bước bị chặn cùng thông báo lỗi và phần đã xác minh.

- Lần thử đầu trên một tài khoản đăng ký qua AWS Builder ID (dạng "project" có hạn mức chi tiêu) bị chặn: `AccessDeniedException ... secretsmanager:CreateSecret ... with an explicit deny in a service control policy`. Tài khoản này thuộc một AWS Organization do AWS quản lý, nên SCP của Organization chặn quyền dù IAM user có `AdministratorAccess`. Đã chuyển sang AWS account chuẩn (đăng ký "advanced", gói Paid) và tạo IAM user riêng cho CLI.
- Chạy script trong Git Bash trên Windows phát sinh 3 lỗi đường dẫn và Python, đã sửa trong script:
  - `aws.exe` không đọc được `file:///tmp/...`. Đã đổi sang đường dẫn Windows bằng `cygpath -m` cho file secret tạm và `infra.yaml`.
  - Máy không có lệnh `python3`. Script đã chuyển sang dùng `python`.
  - Tên log group `/ecs/...` bị Git Bash đổi thành đường dẫn Windows. Đã thêm `MSYS_NO_PATHCONV=1` cho lệnh `logs`.
