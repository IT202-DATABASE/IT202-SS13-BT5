-- ==============================================
-- 1. TRIỂN KHAI TRIGGER TỰ ĐỘNG HÓA THANH TOÁN
-- ==============================================

DROP TRIGGER IF EXISTS AutoDeductWallet;

DELIMITER //

CREATE TRIGGER AutoDeductWallet
BEFORE INSERT ON Service_Usages
FOR EACH ROW
BEGIN
    -- Khai báo các biến cục bộ
    DECLARE v_service_price DECIMAL(18,2);
    DECLARE v_wallet_balance DECIMAL(18,2);
    DECLARE v_wallet_status VARCHAR(20);

    -- Tra cứu đơn giá dịch vụ
    SELECT price INTO v_service_price
    FROM Services 
    WHERE service_id = NEW.service_id;

    -- Tra cứu thông tin ví của bệnh nhân
    SELECT balance, status INTO v_wallet_balance, v_wallet_status
    FROM Wallets 
    WHERE patient_id = NEW.patient_id;

    -- Kiểm tra Ràng buộc 1: Thẻ khóa
    IF v_wallet_status = 'Inactive' THEN
        SIGNAL SQLSTATE '45000' 
        SET MESSAGE_TEXT = 'Thất bại: Ví trả trước đang bị khóa';
    END IF;

    -- Kiểm tra Ràng buộc 2: Cháy ví (Số dư không đủ)
    IF v_wallet_balance < v_service_price THEN
        SIGNAL SQLSTATE '45000' 
        SET MESSAGE_TEXT = 'Thất bại: Số dư ví không đủ để thanh toán';
    END IF;

    -- Thỏa mãn mọi điều kiện: Gán giá thực tế vào lịch sử sử dụng
    SET NEW.actual_price = v_service_price;

    -- Trừ tiền trong ví bệnh nhân
    UPDATE Wallets
    SET balance = balance - v_service_price
    WHERE patient_id = NEW.patient_id;

END //

DELIMITER ;

-- ==============================================
-- 2. KIỂM THỬ 3 KỊCH BẢN (TEST CASES)
-- ==============================================

-- Kịch bản 1: Giao dịch hợp lệ (Ví có tiền 500k, trạng thái Active, Khám 200k)
-- Giao dịch sẽ thành công, ví bệnh nhân 1 bị trừ 200k (còn 300k).
INSERT INTO Service_Usages (patient_id, service_id) 
VALUES (1, 1);

-- Kiểm tra lại số dư ví của Bệnh nhân 1 để chứng minh tiền đã bị trừ
SELECT patient_id, balance, status 
FROM Wallets 
WHERE patient_id = 1;


-- Kịch bản 2: Thẻ khóa (Ví bệnh nhân 3 có 1.000k nhưng đang Inactive)
-- Giao dịch sẽ bị chặn và báo lỗi: "Thất bại: Ví trả trước đang bị khóa"
INSERT INTO Service_Usages (patient_id, service_id) 
VALUES (3, 1);


-- Kịch bản 3: Cháy ví (Ví bệnh nhân 2 có 50k, đòi khám dịch vụ 200k)
-- Giao dịch sẽ bị chặn và báo lỗi: "Thất bại: Số dư ví không đủ để thanh toán"
INSERT INTO Service_Usages (patient_id, service_id) 
VALUES (2, 1);