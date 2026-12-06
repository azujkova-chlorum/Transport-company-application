package com.example.transportcompanyapplication.service;

import com.example.transportcompanyapplication.dto.ReleaseBoardItem;
import com.example.transportcompanyapplication.model.Car;
import com.example.transportcompanyapplication.model.Driver;
import com.example.transportcompanyapplication.model.Inspection;
import com.example.transportcompanyapplication.model.MedicalCheck;
import com.example.transportcompanyapplication.model.Route;
import com.example.transportcompanyapplication.model.Waybill;
import com.example.transportcompanyapplication.repository.CarRepository;
import com.example.transportcompanyapplication.repository.InspectionRepository;
import com.example.transportcompanyapplication.repository.MedicalCheckRepository;
import com.example.transportcompanyapplication.repository.RouteRepository;
import com.example.transportcompanyapplication.repository.WaybillRepository;
import com.example.transportcompanyapplication.repository.WorkOrderRepository;
import com.example.transportcompanyapplication.service.api.ReleaseService;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

@Service
public class ReleaseServiceImpl implements ReleaseService {
    private final CarRepository carRepository;
    private final InspectionRepository inspectionRepository;
    private final MedicalCheckRepository medicalCheckRepository;
    private final WorkOrderRepository workOrderRepository;
    private final WaybillRepository waybillRepository;
    private final RouteRepository routeRepository;

    public ReleaseServiceImpl(CarRepository carRepository, InspectionRepository inspectionRepository,
                              MedicalCheckRepository medicalCheckRepository, WorkOrderRepository workOrderRepository,
                              WaybillRepository waybillRepository, RouteRepository routeRepository) {
        this.carRepository = carRepository;
        this.inspectionRepository = inspectionRepository;
        this.medicalCheckRepository = medicalCheckRepository;
        this.workOrderRepository = workOrderRepository;
        this.waybillRepository = waybillRepository;
        this.routeRepository = routeRepository;
    }

    @Override
    public List<ReleaseBoardItem> getBoard() {
        List<ReleaseBoardItem> board = new ArrayList<>();
        for (Car car : carRepository.findAll(Sort.by("id"))) {
            board.add(toBoardItem(car));
        }
        return board;
    }

    @Override
    public List<String> checkRelease(Long carId, Long driverId) {
        if (driverId == null) {
            return Collections.singletonList("Не назначен водитель");
        }
        return waybillRepository.checkRelease(carId, driverId);
    }

    @Override
    public List<Route> getRoutes() {
        return routeRepository.findAll(Sort.by("id"));
    }

    private ReleaseBoardItem toBoardItem(Car car) {
        Driver driver = car.getDriver();
        Long driverId = driver == null ? null : driver.getId();
        ReleaseBoardItem item = new ReleaseBoardItem();
        item.setId(car.getId());
        item.setGarageNo(car.getGarageNo());
        item.setBrand(car.getBrand());
        item.setModel(car.getModel());
        item.setLicensePlate(car.getLicensePlate());
        item.setVehicleClass(car.getVehicleClass());
        item.setStatus(car.getStatus());
        item.setDriverId(driverId);
        item.setKmBeforeTo1(car.getKmBeforeTo1());
        item.setKmBeforeTo2(car.getKmBeforeTo2());
        item.setKmBeforeKr(car.getKmBeforeKr());
        if (driver != null) {
            item.setDriverName(driver.getLastName() + " " + driver.getFirstName().charAt(0) + ". "
                    + driver.getMiddleName().charAt(0) + ".");
            MedicalCheck check = medicalCheckRepository.findTodayByDriver(driverId);
            item.setDriverAdmitted(check != null && check.getAdmitted());
        } else {
            item.setDriverAdmitted(false);
        }
        Inspection inspection = inspectionRepository.findTodayPreTrip(car.getId());
        item.setInspected(inspection != null && Boolean.TRUE.equals(inspection.getPassed()));
        item.setOpenOrders(workOrderRepository.countOpenByCar(car.getId()));
        Waybill waybill = waybillRepository.findOpenByCar(car.getId());
        if (waybill != null) {
            Route route = routeRepository.findById(waybill.getRouteId()).orElse(null);
            item.setWaybill(waybill.getNumber() + " / " + (route == null ? "" : route.getNumber()));
        }
        item.setReasons(checkRelease(car.getId(), driverId));
        return item;
    }
}
