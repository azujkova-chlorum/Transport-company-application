package com.example.transportcompanyapplication.service;

import com.example.transportcompanyapplication.correcting.model.CategoryOfExploitationType;
import com.example.transportcompanyapplication.correcting.utils.CategoryOfExploitation;
import com.example.transportcompanyapplication.correcting.utils.CoeffK1;
import com.example.transportcompanyapplication.correcting.utils.CoeffK3;
import com.example.transportcompanyapplication.dto.NewCoordinatesOfCar;
import com.example.transportcompanyapplication.exceptions.ResourceNotFoundException;
import com.example.transportcompanyapplication.model.Car;
import com.example.transportcompanyapplication.model.CorrectingData;
import com.example.transportcompanyapplication.repository.CarRepository;
import com.example.transportcompanyapplication.repository.CorrectingRepository;
import com.example.transportcompanyapplication.repository.HistoryRepository;
import com.example.transportcompanyapplication.service.api.CarService;
import com.example.transportcompanyapplication.util.PatchMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
public class CarServiceImpl extends CommonServiceImpl<Car, Long> implements CarService {

    private final CarRepository carRepository;
    private final CorrectingRepository correctingRepository;
    private final HistoryRepository historyRepository;

    public CarServiceImpl(CarRepository repository, PatchMapper<Car> mapper, CorrectingRepository correctingRepository, HistoryRepository historyRepository) {
        super(repository,mapper);
        this.carRepository = repository;
        this.correctingRepository = correctingRepository;
        this.historyRepository = historyRepository;
    }

    @Override
    public Car save(Car car) {
        correctCarKilometrage(car);
        car.setDefaultKmBefore();
        car.setAvgKilometrage(getDefaultAvgKilometrage());
        return super.save(car);
    }

    private Double getDefaultAvgKilometrage() {
        return repository.findAll().stream()
                .filter(car -> car.getAvgKilometrage() != null)
                .mapToDouble(Car::getAvgKilometrage)
                .summaryStatistics()
                .getAverage();
    }

    @Transactional
    public Car updateCoordinates(Long id, NewCoordinatesOfCar newCoordinates) {
        carRepository.lockById(id);
        Car updatedCar = findById(id);
        updatedCar.setLatitude(newCoordinates.getLatitude());
        updatedCar.setLongitude(newCoordinates.getLongitude());
        repository.update(updatedCar);
        return this.findById(id);
    }

    @Transactional
    public Car doTo1(Long id) {
        return performMaintenance(id, "TO1");
    }

    @Transactional
    public Car doTo2(Long id) {
        return performMaintenance(id, "TO2");
    }

    @Transactional
    public Car doKr(Long id) {
        return performMaintenance(id, "KR");
    }

    private Car performMaintenance(Long id, String type) {
        if (!carRepository.performMaintenance(id, type)) {
            throw new ResourceNotFoundException("Resource with id = " + id + " not found");
        }
        return findById(id);
    }

    @Transactional
    public void correctCarKilometrage(Long id) {
        carRepository.lockById(id);
        Car car = repository.getById(id);
        double previousTo1 = car.getFactTo1();
        double previousTo2 = car.getFactTo2();
        double previousKr = car.getFactKr();
        correctCarKilometrage(car);
        car.recalculateKmBefore(previousTo1, previousTo2, previousKr);
        super.save(car);
    }

    @Transactional
    public void correctAllCarKilometrage() {
        for (Long id : carRepository.findAllIds()) {
            correctCarKilometrage(id);
        }
    }

    public void updateAvgKilometrage() {
        List<Car> allCars = repository.findAll();
        for (Car car : allCars) {
            this.updateAvgKilometrage(car);
            repository.update(car);
        }
    }

    private void updateAvgKilometrage(Car car) {
        Integer numOfDays = historyRepository.getNumOfDays(car.getId());
        Double allKilometrage = historyRepository.getAllKilometrage(car.getId());
        if (numOfDays.equals(0)) {
            car.setAvgKilometrage(getDefaultAvgKilometrage());
        } else {
            car.setAvgKilometrage(allKilometrage / numOfDays);
        }
    }

    private void correctCarKilometrage(Car car) {
        CorrectingData correctingData = correctingRepository.findById(1L).orElseThrow(
                ()-> new ResourceNotFoundException("Не удалось получить доступ к данным коррекции пробега!"));
        CategoryOfExploitationType categoryOfExploitationType = CategoryOfExploitation.getCategoryOfExploitation(correctingData.getReliefType(),
                correctingData.getRoadType(), correctingData.getCityType());
        Double K1TO = CoeffK1.getCoeffK1TO(categoryOfExploitationType);
        Double K1KR = CoeffK1.getCoeffK1KR(categoryOfExploitationType);
        Double K3TO = CoeffK3.getCoeffK3TO(correctingData.getClimateType());
        Double K3KR = CoeffK3.getCoeffK3KR(correctingData.getClimateType());
        car.correctKilometrage(K1TO, K3TO, K1KR, K3KR);
    }

}
