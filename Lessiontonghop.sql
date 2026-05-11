/*
Phân tích I/O:
+)Tham số đầu vào (IN):
p_patient_id (INT): Để xác định ai là người mua.
p_product_id (INT): Để xác định mặt hàng cần mua.
p_quantity (INT): Số lượng đặt mua.
+)Tham số đầu ra (OUT):
p_status_message (VARCHAR): Để trả về chuỗi thông báo kết quả cho phía Backend/Người dùng.
Lý do dùng OUT: Vì yêu cầu đầu ra là một "Thông báo trạng thái" hiển thị lên màn hình, tham số OUT cho phép Procedure trả 
về dữ liệu kiểu chuỗi sau khi xử lý xong logic bên trong.

Thiết kế luồng:
Khai báo biến cục bộ: v_price, v_total_amount, v_stock, v_wallet_balance, v_wallet_status.
Bắt đầu Giao dịch: START TRANSACTION.
Kiểm tra các ràng buộc (Chốt kiểm soát):
Lấy thông tin sản phẩm (Giá, tồn kho). Nếu không đủ tồn kho -> Trả về lỗi & ROLLBACK.
Lấy thông tin ví (Số dư, trạng thái). Nếu ví Inactive -> Trả về lỗi & ROLLBACK.
Tính Thành tiền = Số lượng * Đơn giá. Nếu số dư < Thành tiền -> Trả về lỗi & ROLLBACK.
Thực thi cập nhật:
UPDATE Products: Trừ số lượng tồn kho.
UPDATE Wallets: Trừ số dư tiền.
Xác nhận: COMMIT và trả về thông báo thành công.
Xử lý ngoại lệ: Sử dụng EXIT HANDLER FOR SQLEXCEPTION để ROLLBACK nếu có lỗi hệ thống bất ngờ (mất kết nối, sai cú pháp...).
*/
DELIMITER //

CREATE PROCEDURE ProcessEquipmentPurchase(
    IN p_patient_id INT,
    IN p_product_id INT,
    IN p_quantity INT,
    OUT p_status_message VARCHAR(255)
)
BEGIN
    DECLARE v_price DECIMAL(18,2);
    DECLARE v_stock INT;
    DECLARE v_total_amount DECIMAL(18,2);
    DECLARE v_wallet_balance DECIMAL(18,2);
    DECLARE v_wallet_status VARCHAR(20);
    -- Xử lý lỗi hệ thống bất ngờ
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_status_message = 'Thất bại: Lỗi hệ thống bất ngờ!';
    END;

    START TRANSACTION;
    -- 1. Lấy thông tin sản phẩm và Khóa dòng (FOR UPDATE) để tránh xung đột
    SELECT price, stock INTO v_price, v_stock 
    FROM Products WHERE product_id = p_product_id FOR UPDATE;
    -- 2. Lấy thông tin ví
    SELECT balance, status INTO v_wallet_balance, v_wallet_status 
    FROM Wallets WHERE patient_id = p_patient_id FOR UPDATE;
    -- 3. Kiểm tra các điều kiện ràng buộc
    IF v_stock < p_quantity THEN
        SET p_status_message = 'Thất bại: Kho không đủ sản phẩm';
        ROLLBACK;
    ELSEIF v_wallet_status = 'Inactive' THEN
        SET p_status_message = 'Thất bại: Ví đang bị khóa';
        ROLLBACK;
    ELSE
        -- Tính toán thành tiền
        SET v_total_amount = v_price * p_quantity;

        IF v_wallet_balance < v_total_amount THEN
            SET p_status_message = 'Thất bại: Số dư ví không đủ';
            ROLLBACK;
        ELSE
            -- 4. Thực hiện các thao tác đồng bộ
            UPDATE Products 
            SET stock = stock - p_quantity 
            WHERE product_id = p_product_id;

            UPDATE Wallets 
            SET balance = balance - v_total_amount 
            WHERE patient_id = p_patient_id;
            COMMIT;
            SET p_status_message = 'Thành công: Đã xử lý đơn hàng';
        END IF;
    END IF;
END //

DELIMITER ;

CALL ProcessEquipmentPurchase(1, 1, 0, @msg1); 
SELECT @msg1;

CALL ProcessEquipmentPurchase(1, 1, 1000, @msg2);
SELECT @msg2; 

CALL ProcessEquipmentPurchase(2, 1, 1, @msg3);
SELECT @msg3; 

CALL ProcessEquipmentPurchase(3, 1, 1, @msg4);
SELECT @msg4;