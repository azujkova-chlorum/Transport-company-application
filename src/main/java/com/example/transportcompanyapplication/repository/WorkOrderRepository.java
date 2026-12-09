package com.example.transportcompanyapplication.repository;

import com.example.transportcompanyapplication.model.WorkOrder;
import com.example.transportcompanyapplication.repository.extended.ExtendedRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface WorkOrderRepository extends ExtendedRepository<WorkOrder, Long> {
    @Query(value = "SELECT * FROM work_orders WHERE status <> 'CLOSED' OR closed_at > now() - interval '7 days' " +
            "ORDER BY (status = 'CLOSED'), id DESC", nativeQuery = true)
    List<WorkOrder> findActual();

    @Query(value = "SELECT set_work_order_status(CAST(?1 AS integer), ?2)", nativeQuery = true)
    boolean setStatus(Long id, String status);

    @Query(value = "SELECT count(*) FROM work_orders WHERE car_id = ?1 AND status <> 'CLOSED' AND source <> 'PLAN'",
            nativeQuery = true)
    Integer countOpenByCar(Long carId);
}
